// Apollo 11. Follow Eagle into the Sea of Tranquility, stay on the ground
// through the radio call, then look almost straight up past the spacecraft.
// World axes: metres, x east, y up, z south, the landing site at the origin.
import { Camera, Planet, RenderTarget, keys, loadEarth, prog, v3, type Shot, type Vec3 } from '@engine';
import { beat, cues, scratch } from '../lib';
import './civilization';

const DEG = Math.PI / 180;
// NASA HLS-PAP-039, table 3.6-1, 20 July 1969 at 20:17:39 UTC.
function direction(azimuth: number, elevation: number): Vec3 {
  const a = azimuth * DEG, e = elevation * DEG;
  return [Math.sin(a) * Math.cos(e), Math.sin(e), -Math.cos(a) * Math.cos(e)];
}
const SUN = direction(88.8, 10.7);
const BAKE_SIZE = 1600;
const BAKE_RES = 2048;
const BAKE_FAR = 24000;
const ML = beat('moonlanding');
/** Cut from the whole Earth to low orbit. */
const NE = beat('nightearth').start;
/** The lander stands on its pads: the engine stops half a metre up and it drops in lunar gravity. */
const T_SET = cues.eagleLands + Math.sqrt(1 / 1.62) / 2.2;

// Mean sub-Earth point, neglecting libration. Seen from 0.67 N, 23.47 E,
// Earth is high to the west. Angular radius at mean lunar distance.
const EARTH_DIR = direction(269, 66.5);
const EARTH_ANG = Math.asin(6371 / 384400);
const NORTH: Vec3 = [0, 0, -1];
const RIGHT = v3.norm(v3.cross(EARTH_DIR, NORTH));
const SKY_UP = v3.cross(RIGHT, EARTH_DIR);
// In the planet renderer +y is celestial north. Rotate the observer's
// whole frame (including the sunlight) so the Earth keeps the same phase.
const skyDir = (v: Vec3): Vec3 => [v3.dot(v, RIGHT), v3.dot(v, SKY_UP), -v3.dot(v, EARTH_DIR)];

const rows = (a: Vec3, b: Vec3, c: Vec3) => [a[0], b[0], c[0], a[1], b[1], c[1], a[2], b[2], c[2]];

/** The baked ground, made once: fine round the site, coarse out to the horizon. */
let baked: { near: RenderTarget; far: RenderTarget } | null = null;
function terrain(c: Parameters<Shot['render']>[0]) {
  if (baked) return baked;
  const gl = c.gl;
  const blend = gl.isEnabled(gl.BLEND);
  gl.disable(gl.BLEND);
  const prog = c.e.program('#define TERRAIN_BAKE\n#include <arrow-of-time/lunar>', 'lunar-bake');
  const bake = (res: number, size: number, layers: number) => {
    const rt = new RenderTarget(gl, res, res, { format: 'rgba16f', filter: 'linear', wrap: 'clamp' });
    rt.bind();
    c.fullscreen(prog, { uBakeSize: size, uSunDir: SUN, uBakeLayers: layers });
    return rt;
  };
  baked = { near: bake(BAKE_RES, BAKE_SIZE, 4), far: bake(1024, BAKE_FAR, 2) };
  c.target.bind();
  if (blend) gl.enable(gl.BLEND);
  return baked;
}

// ------------------------------------------------------------------ the descent
/** The lander's height (its footpads above the ground): fast from high up, slow at the end; the
 * engine stops half a metre up and it drops onto its pads. */
function lmHeight(time: number): number {
  const L = cues.eagleLands;
  if (time >= L) return Math.max(0, 0.5 - 0.5 * 1.62 * Math.pow((time - L) * 2.2, 2));
  return keys(time, [[ML.start - 0.4, 440], [ML.start + 1.0, 200, 'outSine'], [ML.start + 2.2, 85], [ML.start + 3.2, 32], [L - 1.2, 10], [L - 0.5, 2.6], [L, 0.5, 'outSine']]);
}

/** The lander's frame: drifting in from the north-east, pitched back to brake, upright at the end. */
function lmPose(time: number) {
  const h = lmHeight(time);
  const u = Math.min(1, Math.max(0, (cues.eagleLands - time) / (cues.eagleLands - ML.start + 0.4)));
  const pos: Vec3 = [70 * Math.pow(u, 1.6), h, -45 * Math.pow(u, 1.6)];
  const pitch = 13 * DEG * Math.min(1, u * 1.6);
  const yaw = (-90 + 25 * u) * DEG;
  // The lander leans back against its drift (its +z front turned up).
  const c = Math.cos(yaw), s = Math.sin(yaw);
  const cp = Math.cos(pitch), sp = Math.sin(pitch);
  const x: Vec3 = [c, 0, -s];
  const z0: Vec3 = [s, 0, c];
  const y: Vec3 = v3.add(v3.scale([0, 1, 0], cp), v3.scale(z0, -sp));
  const z: Vec3 = v3.add(v3.scale(z0, cp), v3.scale([0, 1, 0], sp));
  return { pos, rot: rows(x, y, z) };
}

/** The dust: from 40 m up the exhaust starts scouring the ground; at the engine's cut it is gone. */
function dustAt(time: number, lm: Vec3): number[] {
  const h = lmHeight(time);
  const on = time < cues.eagleLands ? Math.min(1, Math.max(0, (40 - h) / 32)) : Math.max(0, 1 - (time - cues.eagleLands) / 0.25);
  return [lm[0], lm[2], on, time - ML.start];
}

/** High over the lander on the Sun's side, closing in and coming down with it (always above it
 * until it is nearly down), to finish low beside it as it lands, its shadow reaching out west. */
function descentCamera(time: number, lm: Vec3): { pos: Vec3; target: Vec3; fov: number } {
  const t0 = ML.start - 0.4, t1 = cues.eagleLands - 0.6;
  const u = Math.min(1, Math.max(0, (time - t0) / (t1 - t0)));
  const e = u * u * (3 - 2 * u);
  // Round from the north-east to the south-east as it comes down.
  const az = (-40 + 88 * e) * DEG;
  const dist = keys(time, [[t0, 150], [ML.start + 2.0, 70, 'inOutSine'], [t1, 31, 'inOutSine']]);
  const above = keys(time, [[t0, 120], [ML.start + 2.0, 45, 'inOutSine'], [ML.start + 3.4, 16, 'inOutSine'], [t1, 4.3, 'inOutSine']]);
  const pos: Vec3 = v3.add(lm, [dist * Math.cos(az), above, dist * Math.sin(az)]);
  const target = v3.add(lm, [0, 2.6, 0]);
  return { pos, target, fov: keys(time, [[t0, 30], [t1, 40, 'inOutSine']]) };
}

// ------------------------------------------------------------------ Tranquility Base
// Keep the shadow stretching across the frame while the voice comes
// through. Cut to the reverse angle on the change of chord.
function landedCamera(time: number) {
  const t = prog(time, T_SET, cues.reflection, 'inOutSine');
  const az = (48 + t*36) * DEG, dist = 31 - 10*t;
  const pos: Vec3 = [dist*Math.cos(az), 4.3 - t*2.6, dist*Math.sin(az)];
  return { pos, target: [1.5*t, 2.6, 0] as Vec3, fov: 40 - t*4 };
}

function lookBack(time: number) {
  const t = prog(time, cues.reflection, NE, 'inOutSine');
  const pos: Vec3 = [4.51 + 1.25*t, 0.45, -1.65-0.44*t];
  const fov = 35 * Math.pow(6.9/35,t);
  const offset = 2*Math.tan(0.5*DEG*fov);
  const fwd = v3.add(EARTH_DIR, v3.scale(v3.add(v3.scale(RIGHT,0.083),v3.scale(SKY_UP,-0.226)),offset*(1-t)));
  return { pos, target: v3.add(pos, fwd), fov };
}

// Focus pulls away from Eagle to infinity. Only the nearby hardware
// contributes to the defocused layer. Its colour is already premultiplied.
const FOREGROUND = `
in vec2 vUv; out vec4 fragColor;
uniform sampler2D uNearLayer;
uniform vec2 uRes;
uniform float uCircle;
void main() {
  vec4 sum = vec4(0.0);
  vec2 r = vec2(1.0,0.0);
  for(int i=0;i<40;i++){
    float rho = sqrt((float(i)+0.5)/40.0);
    sum += texture(uNearLayer, vUv+r*rho*uCircle*(uRes.y/uRes));
    r = mat2(-0.73737,0.67549,-0.67549,-0.73737)*r;
  }
  fragColor = sum * 0.025;
}`;

export function moonLanding(): Shot<{ planet: Planet; cam: Camera; foreground: RenderTarget }> {
  return {
    id: 'moonlanding',
    start: ML.start - 0.4,
    end: NE,
    fadeIn: 0.8,
    cuts: [cues.reflection],
    motionBlur: (time) => (time < T_SET || time >= cues.reflection ? 3 : 2),
    async setup(e) {
      return { foreground: scratch(e, 1), planet: new Planet(e, await loadEarth(e)), cam: new Camera({ fov: 40, near: 0.05, far: 1e6 }) };
    },
    render(c, s) {
      const time = c.time;
      const tex = terrain(c);
      const landed = time >= T_SET;
      const lm = lmPose(time);
      const sky = time >= cues.reflection;
      const cam = sky ? lookBack(time) : landed ? landedCamera(time) : descentCamera(time, lm.pos);
      if (sky) {
        const D = 1e5;
        s.cam.set({ pos: [0,0,0], target: skyDir(v3.sub(cam.target,cam.pos)), up: skyDir([0,1,0]), fov: cam.fov });
        s.planet.draw(c, s.cam, {
          center: [0, 0, -D], radius: D*Math.sin(EARTH_ANG), yaw: 47*DEG, spin: 0, tilt: 0.34,
          sunDir: skyDir(SUN), earth: 1, clouds: 0.61, storm: 0.87, cloudT: 0.8,
          atmo: 0.58, atmoColor: [0.3, 0.55, 1.0], glint: 0.3,
        });
      }
      s.cam.set({ ...cam, up: [0, 1, 0] });
      if (sky) {
        s.foreground.clear(0,0,0,0);
        c.gl.disable(c.gl.BLEND);
      } else c.gl.enable(c.gl.BLEND);
      c.gl.blendFunc(c.gl.ONE, c.gl.ONE_MINUS_SRC_ALPHA);
      c.fullscreen(c.e.program('#include <arrow-of-time/moonlanding>', 'moonlanding'), {
        ...s.cam.uniforms(),
        uTerrain: tex.near,
        uTerrainFar: tex.far,
        uBakeSize: BAKE_SIZE,
        uBakeFar: BAKE_FAR,
        uSunDir: SUN,
        uSunE: sky ? 1.48 : 2.8,
        uLmPos: lm.pos,
        uLmRot: lm.rot,
        uProbes: time < cues.eagleLands - 0.3 ? 1 : 0,
        uDust: dustAt(time, lm.pos),
      });
      if (sky) {
        c.target.bind();
        c.gl.enable(c.gl.BLEND);
        c.fullscreen(c.e.program(FOREGROUND, 'eagle.focus'), {
          uNearLayer: s.foreground,
          uCircle: 0.0035 + 0.0115*prog(time, cues.reflection, cues.reflection+1.75, 'inOutSine'),
        });
      }
      c.gl.disable(c.gl.BLEND);
    },
  };
}
