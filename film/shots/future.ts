// Act VI: the future, from the clock resuming to the death of the Sun (the end of time is in end.ts).
import {
  Camera,
  Planet,
  Sprites,
  keys,
  prog,
  rng,
  starSphere,
  v3,
  type RenderTarget,
  type Shot,
  type Vec3,
} from '@engine';
import type { Look } from '@engine';
import { beat, cues, scratch, span } from '../lib';
import { basin } from './sun';
import { endShots } from './end';

// ------------------------------------------------------------------ the constellations dissolve
// Big Dipper stars: position (deg, RA-offset x cos dec, dec offset) and proper motion (mas/yr).
// Positions, proper motions and magnitudes from the Hipparcos catalogue (ESA).
const DIPPER: { x: number; y: number; pmx: number; pmy: number; m: number }[] = [
  { x: -11.36, y: 6.25, pmx: -134, pmy: -35, m: 1.8 },
  { x: -11.63, y: 0.88, pmx: 82, pmy: 34, m: 2.4 },
  { x: -4.27, y: -1.81, pmx: 108, pmy: 11, m: 2.4 },
  { x: -1.21, y: 1.53, pmx: 104, pmy: 8, m: 3.3 },
  { x: 4.25, y: 0.46, pmx: 112, pmy: -9, m: 1.8 },
  { x: 8.48, y: -0.57, pmx: 120, pmy: -22, m: 2.2 },
  { x: 11.82, y: -6.19, pmx: -121, pmy: -15, m: 1.9 },
];

const DRIFT = `
#include <common>
#include <color>
in vec2 vUv; out vec4 fragColor;
uniform vec2 uRes; uniform float uAspect, uGTime;
uniform vec2 uNow[7], uThen[7];
uniform float uMag[7], uLines, uSky, uTrail;
// Distance to the segment a-b (x) and how far along it the nearest point is, 0..1 (y).
vec2 seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; float h = saturate(dot(pa, ba) / max(dot(ba, ba),1e-10)); return vec2(length(pa - ba * h), h); }
void main() {
  vec2 p = centered(vUv, uAspect);
  float px = 1.0 / uRes.y;
  vec3 col = vec3(0.0);
  // Let the familiar figure appear once, then leave the stars to move.
  int A[7] = int[7](0, 1, 2, 3, 4, 5, 3);
  int B[7] = int[7](1, 2, 3, 4, 5, 6, 0);
  float ln = 0.0;
  for (int i = 0; i < 7; i++) {
    vec2 a = uNow[A[i]], b = uNow[B[i]];
    vec2 d = seg(p, a, b);
    float len = length(b - a);
    float gap = smoothstep(0.011, 0.016, d.y * len) * smoothstep(0.011, 0.016, (1.0 - d.y) * len);
    ln += exp(-pow(d.x / (px * 1.0), 2.0)) * gap;
  }
  col += vec3(0.47,0.64,1.) * min(ln,1.) * 0.106*uLines;
  for (int i = 0; i < 7; i++) {
    vec2 q = p - uNow[i];
    float d = length(q);
    float b = pow(2.512, -(uMag[i] - 1.5)) * 8.5;
    vec3 tint = blackbody(i == 0 ? 4700.0 : 9500.0);
    // The path each star has travelled, fading back towards where it began.
    vec2 tr = seg(p, uThen[i], uNow[i]);
    col += tint * exp(-pow(tr.x / (px * 1.2), 2.0)) * tr.y * tr.y * 0.1 * b * uTrail;
    // The star: a point, a little glare, and a fine four-pointed glint.
    float sig = px * 1.3;
    float glint = (exp(-abs(q.y) / (px * 0.8)) * exp(-abs(q.x) / (px * 9.0)) + exp(-abs(q.x) / (px * 0.8)) * exp(-abs(q.y) / (px * 9.0))) * 0.05;
    col += tint * b * (exp(-d * d / (2.0 * sig * sig)) + exp(-d / (px * 5.0)) * 0.05 + glint);
  }
  fragColor = vec4(col*uSky, 1.0);
}`;

// Field stars wander too, each trailing the last third of its journey like a long exposure.
// The trail is drawn inside the star's own sprite: the vertex hook enlarges the quad to hold it
// (and keeps the star's flux), the fragment hook draws the point and the fading streak behind it.
const WANDER = `
uniform float uYears;
const float RATE = 6e-7;       // radians per year for a star of unit proper motion
const float TRAIL = 0.32;      // the fraction of its journey a star trails behind it
vec3 animate(vec3 p, vec4 x, inout vec3 col, inout float size) {
  vec3 n = normalize(p);
  vec3 u = normalize(cross(n, vec3(0.0, 1.0, 0.0)));
  vec3 v = cross(u, n);
  vec3 q = normalize(n + (u * x.x + v * x.y) * uYears * RATE) * length(p);
  float pxPerRad = uProj[1][1] * uRes.y * 0.5;
  float z = -(uView * vec4(q + uCamPos * uSkyFollow, 1.0)).z;
  float own = size / z * pxPerRad;                       // the star's own sigma in pixels
  float trail = length(x.xy) * uYears * RATE * TRAIL * pxPerRad;
  col *= min(own * own / (uMinPx * uMinPx), 1.0);
  size = max((trail + 6.0 * uMinPx) / uExtent, uMinPx) * z / pxPerRad;
  return q;
}`;
const WANDER_SHADE = `
uniform float uYears, uMinPx, uExtent;
uniform mat4 uProj;
uniform vec2 uRes;
const float RATE = 6e-7;
const float TRAIL = 0.32;
vec4 shade(vec2 q, vec3 col, vec4 x) {
  float trail = length(x.xy) * uYears * RATE * TRAIL * uProj[1][1] * uRes.y * 0.5;
  vec2 p = q * max((trail + 6.0 * uMinPx) / uExtent, uMinPx);   // pixels from the star
  float s2 = uMinPx * uMinPx;
  float g = exp(-0.5 * dot(p, p) / s2);
  if (trail > 0.5) {
    vec2 dir = normalize(x.xy);
    float along = -dot(p, dir), across = dot(p, vec2(-dir.y, dir.x));
    float h = saturate(along / trail);
    // The streak carries about half the star's light, brightest just behind it.
    g += step(0.0, along) * (1.0 - h) * (1.0 - h) * exp(-0.5 * across * across / s2) * min(3.8 * uMinPx / trail, 0.6);
  }
  return vec4(col * g, g);
}`;

// A continuous move from the pale blue dot to a sunset on Mars, then up
// past the rim of the canyon. The Big Dipper is still there when night falls.
function mars(): Shot<{ sky: Sprites; cam: Camera }> {
  const start = beat('turn').start;
  const next = beat('drift').start;
  return {
    ...span('drift', { dIn: 1.2, dOut: 1.0 }),
    id: 'mars',
    start: start - 0.6,
    motionBlur: 2,
    setup(e) {
      // Most stars are far away and barely move in a hundred thousand years; the few near ones
      // cross the sky.
      const r = rng(228);
      const d = starSphere(r, { count: 16000, brightness: 0.4 });
      for (let i = 0; i < d.count; i++) {
        const near = 0.2 + 2.8 * Math.pow(r.next(), 5);
        d.extra!.set([r.gauss() * near, r.gauss() * near, 0, 0], i * 4);
      }
      return { sky: new Sprites(e, d, { animate: WANDER, shade: WANDER_SHADE }), cam: new Camera({ fov: 40 }) };
    },
    render(c, s) {
      const t = c.time - next;
      const track = prog(c.time, start - 1, next + 0.6, 'inOutSine');
      const tilt = prog(t, -2.65, 1.65, 'inOutSine');
      const rise = prog(c.time, cues.resumeTick - 0.7, beat('mars').start + 0.75, 'inOutSine');
      const night = prog(t, -2.35, 0.01, 'inOutSine');
      c.fullscreen(c.e.program('#include <arrow-of-time/mars>', 'mars'), {
        uDay: rise * (1 - night), uTilt: tilt, uTrack: track, uSunset: 1 - track,
        uWalk: Math.min(9.5, Math.max(0, c.time - cues.resumeTick)),
      });
      const sky = prog(t, -0.88, 0.85, 'inOutSine');
      if (!sky) return;
      const years = keys(t, [[-0.5, 0], [0.8, 0], [5.55, 100000, 'inOutSine']]);
      const scale = 0.026; // screen units per degree, north up and east (increasing RA) left
      const now = DIPPER.map((st) => [-(st.x + (st.pmx * years) / 3.6e6) * scale, (st.y + (st.pmy * years) / 3.6e6) * scale + 0.026 + (1 - tilt) * 0.37]).flat();
      const then = DIPPER.map((st) => [-st.x * scale, st.y * scale + 0.026 + (1 - tilt) * 0.37]).flat();
      s.cam.set({ pos: [0, 0, 0], target: [0, 0.1 - (1 - tilt) * 0.28, -1] });
      s.sky.draw(s.cam, c.time, { uYears: years }, { sky: true, brightness: 0.95 * sky });
      c.gl.enable(c.gl.BLEND);
      c.gl.blendFunc(c.gl.ONE, c.gl.ONE);
      c.fullscreen(c.e.program(DRIFT, 'drift'), {
        uNow: now,
        uThen: then,
        uMag: DIPPER.map((st) => st.m),
        uLines: prog(t, 0.0, 0.9, 'inOutSine') * (1 - prog(t, 1.45, 3.4, 'inOutSine')),
        uSky: sky,
        uTrail: prog(t, 1.2, 3.0, 'inOutSine'),
      });
      c.gl.disable(c.gl.BLEND);
    },
  };
}

// ------------------------------------------------------------------ Earth's oceans boil away
const GIANT = '#include <arrow-of-time/giant>';

const ORBITS = { mercury: 0.39, venus: 0.72, earth: 1.3 };
/** The star's radius (AU) during the swell: past Mercury's orbit, then Venus's. */
const giantR = (t: number) => keys(t, [[-1, 0.26], [0.2, 0.28], [3.6, 1.0, 'inOutSine'], [9, 1.06]]);

/** The inner planets during the swell: to the camera's left of the star, a little in front of it. */
const INNER: Vec3[] = [
  v3.scale(v3.norm([-0.9, 0.05, 0.42]), ORBITS.mercury),
  v3.scale(v3.norm([-0.93, -0.04, 0.36]), ORBITS.venus),
  v3.scale(v3.norm([-0.95, 0.03, 0.3]), ORBITS.earth),
];
/** When the surface reaches each of them (seconds into the beat); Earth survives. */
const SWALLOWED = INNER.map((q, i) => {
  if (i === 2) return Infinity;
  let lo = 0, hi = 9;
  for (let k = 0; k < 30; k++) {
    const mid = (lo + hi) / 2;
    if (giantR(mid) < v3.len(q)) lo = mid;
    else hi = mid;
  }
  return hi;
});

function redGiantSwell(): Shot<{ cam: Camera; sky: Sprites }> {
  const b = beat('redgiant');
  return {
    id: 'redgiant-swell',
    start: b.start,
    end: b.start + 3.1,
    setup: (e) => ({ cam: new Camera({ fov: 40, far: 100 }), sky: new Sprites(e, starSphere(rng(240), { count: 9000, brightness: 0.3 })) }),
    render(c, s) {
      const t = c.time - b.start;
      s.cam.set({
        pos: [keys(t, [[-1, -1.3], [4, -1.0]]), 0.45, keys(t, [[-1, 3.0], [4, 3.3]])],
        target: [keys(t, [[-1, -0.25], [4, -0.05]]), 0.0, 0.0],
      }).pan(-0.2, -0.4 * (1 - prog(t, 0, 3.1, 'inOutSine'))); // Match the disc above the dry basin across the cut.
      s.sky.draw(s.cam, c.time, {}, { sky: true });
      const R = giantR(t);
      const flash = SWALLOWED.map((tE) => (t > tE ? Math.exp(-(t - tE) * 3.2) : 0));
      const uPl = INNER.flatMap((q, i) => [...q, t > SWALLOWED[i] ? 0 : [0.008, 0.013, 0.014][i]]);
      c.gl.enable(c.gl.BLEND);
      c.gl.blendFunc(c.gl.ONE, c.gl.ONE_MINUS_SRC_ALPHA);
      c.fullscreen(c.e.program(GIANT, 'giant'), { ...s.cam.uniforms(), uStar: [0, 0, 0], uR: R, uHeat: 1.0, uDetail: 1, uAtmo: 1, uTurn: 0, uPl, uFlash: flash });
      c.gl.disable(c.gl.BLEND);
    },
  };
}

function redGiantEarth(): Shot<{ planet: Planet; cam: Camera; starCam: Camera }> {
  const b = beat('redgiant');
  // Earth at 1.3 AU; the star, 1 AU in radius, fills half the sky. The view is past Earth's
  // night side, toward the star's limb: Earth in silhouette against the boiling surface.
  const earthAU: Vec3 = [ORBITS.earth, 0, 0];
  const toStar = v3.norm(v3.scale(earthAU, -1));
  return {
    id: 'redgiant-earth',
    start: b.start + 3.1,
    end: b.end,
    setup(e) {
      return { planet: new Planet(e), cam: new Camera({ fov: 42 }), starCam: new Camera({ fov: 42, far: 100 }) };
    },
    render(c, s) {
      const t = c.time - b.start - 3.1;
      // Earth-scale camera (Earth radius 1): behind and to the side of Earth, looking starward.
      // Look 43 degrees off the star's centre: its limb crosses just left of centre, and Earth
      // (shifted left and a little down on screen) sits on the limb, half against the star.
      const dist = keys(t, [[0, 6.2], [5.5, 5.3, 'inOutSine']]);
      const fwd = v3.norm(v3.add(toStar, [0, 0, Math.tan((43 * Math.PI) / 180)]));
      s.cam.set({ pos: v3.scale(fwd, -dist), target: [0, 0, 0], up: [0, 1, 0], roll: 0.04 });
      const { right, up } = s.cam.basis();
      const pos = v3.add(v3.scale(fwd, -dist), v3.add(v3.scale(right, dist * 0.16), v3.scale(up, dist * 0.06)));
      s.cam.set({ pos, target: v3.add(pos, fwd), up: [0, 1, 0], roll: 0.04 });
      // The star is drawn from Earth's position in AU with the same orientation.
      s.starCam.set({ pos: earthAU, target: v3.add(earthAU, fwd), up: [0, 1, 0], roll: 0.04 });
      s.starCam.aspect = c.aspect;
      c.fullscreen(c.e.program(GIANT, 'giant'), {
        ...s.starCam.uniforms(), uStar: [0, 0, 0], uR: giantR(t + 3.1), uHeat: 1.8, uDetail: 2.2, uAtmo: 0.45, uTurn: 0.9,
        uPl: new Array(12).fill(0), uFlash: [0, 0, 0],
      });
      s.planet.draw(c, s.cam, {
        center: [0, 0, 0], radius: 1, spin: c.time * 0.03, tilt: 0.41, yaw: 2.2, sunDir: toStar,
        // Seen from behind: a black disc veined with the glow of its melting crust, ringed by
        // what is left of its air catching the star's light all the way round the limb.
        sunColor: [2.6, 1.0, 0.42], lava: 0.6, crust: 0.8,
        nightGlow: 0.3, atmo: 0.7, atmoColor: [0.75, 0.6, 0.5], atmoHeight: 0.02, glint: 0,
      });
    },
  };
}

// ------------------------------------------------------------------ planetary nebula and white dwarf
// The nebula is a volume (film/shaders/pneb.glsl) marched at reduced resolution; the composite
// adds it to the sky at full resolution with the white dwarf, which is far smaller than a pixel:
// a point, a little glare, and the faint cross a telescope's struts would give it.
const PNEB_COMPOSITE = `
#include <common>
in vec2 vUv; out vec4 fragColor;
uniform sampler2D uSrc;
uniform vec2 uRes, uStarAt;
uniform float uAspect, uStar;
void main() {
  vec3 col = texture(uSrc, vUv).rgb;
  vec2 p = centered(vUv, uAspect) - uStarAt;
  float px = 1.0 / uRes.y;
  float r = length(p);
  float core = exp(-r * r / (2.8 * px * px)) * 60.0 + exp(-r / (px * 5.0)) * 1.2 + exp(-r / 0.02) * 0.1;
  vec2 q = rot2(0.5) * p;
  float cross = exp(-abs(q.y) / (px * 0.9)) * exp(-abs(q.x) / 0.035) + exp(-abs(q.x) / (px * 0.9)) * exp(-abs(q.y) / 0.035);
  col += vec3(0.72, 0.84, 1.0) * (core + cross * 1.6) * uStar;
  fragColor = vec4(col, 1.0);
}`;

function whiteDwarf(): Shot<{ half: RenderTarget; cam: Camera; sky: Sprites }> {
  return {
    ...span('whitedwarf', { dIn: 0, dOut: 0 }),
    setup: (e) => ({ half: scratch(e, 0.75), cam: new Camera({ fov: 38 }), sky: new Sprites(e, starSphere(rng(248), { count: 8000, brightness: 0.3 })) }),
    render(c, s) {
      const t = c.time - beat('whitedwarf').start;
      // The shell is still spreading as we arrive, and slows.
      const expand = keys(t, [[-0.5, 0.6], [6.5, 1.0, 'outQuad']]);
      const az = 0.6 + t * 0.05;
      const el = 0.89 - t * 0.064;
      const dist = 3.34 + 0.124 * t;
      // Bring the remnant toward the centre as the shell clears the lens.
      s.cam.aspect = c.aspect;
      s.cam.set({
        pos: [Math.sin(az) * Math.cos(el) * dist, Math.sin(el) * dist, Math.cos(az) * Math.cos(el) * dist],
        target: [0, 0, 0], roll: 0.26 - t * 0.042,
      }).pan(-0.76 + t * 0.096, 0.03);
      s.half.bind();
      c.fullscreen(c.e.program('#include <arrow-of-time/pneb>', 'pnebula'), { ...s.cam.uniforms(), uExpand: expand, uGain: 1.0 });
      c.target.bind();
      s.sky.draw(s.cam, c.time, {}, { sky: true });
      const at = s.cam.project([0, 0, 0]);
      c.gl.enable(c.gl.BLEND);
      c.gl.blendFunc(c.gl.ONE, c.gl.ONE);
      c.fullscreen(c.e.program(PNEB_COMPOSITE, 'pnebula.composite'), { uSrc: s.half, uStarAt: [(at.x - 0.5) * c.aspect, at.y - 0.5], uStar: 1.0 });
      c.gl.disable(c.gl.BLEND);
    },
  };
}

export function futureShots(): Shot[] {
  return [mars(), basin(true), redGiantSwell(), redGiantEarth(), whiteDwarf(), ...endShots()];
}

/**
 * Look overrides for this file's beats (bloom, streak, exposure, grade...), merged last in
 * project.ts. Return {} outside them so other shots keep the film's look.
 */
export function futureLook(time: number): Partial<Look> {
  // The white dwarf draws its own diffraction cross: keep the anamorphic streak faint beside it
  // (the film's look has it off until a second into the beat, and back up for the merger).
  const wd = beat('whitedwarf');
  if (time > wd.start + 1 && time < wd.end + 0.5) return { streak: keys(time, [[wd.start + 1, 0], [wd.start + 2, 0.03], [wd.end - 0.5, 0.03], [wd.end + 0.5, 0.09]]) };
  return {};
}
