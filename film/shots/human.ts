// Act V: mammals, the first people, cave art, civilization, the space race (the ascent, Sputnik in
// orbit, the Moon landing), Earth at night, NOW.
import { Camera, Planet, RenderTarget, Sprites, loadEarth, allocSprites, keys, prog, rng, starSphere, type Look, type Shot } from '@engine';
import { beat, cues, span } from '../lib';
import { civilization } from './civilization';
import { moonLanding } from './apollo';
import { sputnik, sputnikMoon } from './sputnik';
import { ascent } from './ascent';
import { gaze } from './gaze';
import { PALE_BLUE_DOT } from './end';

// ------------------------------------------------------------------ the age of mammals
// shaders/mammals.glsl: the first clear dawn after the impact winter. The Sun rises through
// the mist of a dead forest with a new one coming up under it; a small mammal watches from a
// fallen trunk.
const MAMMALS_HY = -0.115;
function mammalsLight(time: number) {
  const t = time - beat('mammals').start;
  const dawn = prog(t, -0.6, 5.2, 'inOutSine');
  const pan = keys(t, [[-1, -0.02], [7, 0.035, 'inOutSine']]);
  return { t, dawn, pan, sun: [-0.42, MAMMALS_HY - 0.03 + 0.105 * dawn] as [number, number], elev: -2.5 + 9 * dawn };
}

function mammals(): Shot {
  return {
    ...span('mammals', { dIn: 1.2, dOut: 1.0 }),
    render(c) {
      const m = mammalsLight(c.time);
      c.fullscreen(c.e.program('#include <arrow-of-time/mammals>', 'mammals'), { uT: m.t, uDawn: m.dawn, uPan: m.pan, uSun: m.sun, uElev: m.elev });
    },
  };
}

/** Light shafts from the rising Sun through the dead forest (merged into the look in project.ts). */
export function mammalsLook(time: number): Partial<Look> {
  const b = beat('mammals');
  if (time < b.start - 0.6 || time > b.end + 0.5) return {};
  const m = mammalsLight(time);
  const amt = 0.13 * m.dawn * keys(time, [[b.start - 0.6, 0], [b.start + 0.6, 1], [b.end - 0.5, 1], [b.end + 0.5, 0]]);
  // The far layers move a tenth as far as the camera pans: so does the Sun.
  const u = Math.min(1, Math.max(0, (m.t + 0.6) / 7.1));
  const push = u * u * (3 - 2 * u);
  const width = 1.04 - 0.21 * push;
  return { rays: amt * 0.79, raysCenter: [(m.sun[0] - 0.064 * push) / width / (16 / 9) + 0.5, (m.sun[1] + 0.024 * push) / width + 0.5], raysThreshold: 3.2, raysDecay: 0.97, raysTint: [1.0, 0.82, 0.6] };
}

// ------------------------------------------------------------------ Homo sapiens: dusk on the savanna
// shaders/humans.glsl: a glowing dusk over the rift, giraffes and acacias, a band round a fire on a
// granite kopje, and a meteor that one of them stands up to watch.
function humans(): Shot {
  return {
    ...span('humans', { dIn: 1.0, dOut: 0 }),
    end: cues.lookUp,
    render(c) {
      const t = c.time - beat('humans').start;
      c.fullscreen(c.e.program('#include <arrow-of-time/humans>', 'humans'), {
        uT: t,
        uPan: keys(t, [[-1, -0.03], [9, 0.05, 'inOutSine']]),
        uElev: keys(t, [[-1, -2.2], [9, -5.5, 'inOutSine']]),
      });
    },
  };
}

// ------------------------------------------------------------------ cave hand stencils
function caves(): Shot<{ wall?: RenderTarget }> {
  return {
    ...span('caves', { dIn: 0, dOut: 0.8 }),
    setup: () => ({}),
    render(c, s) {
      if (!s.wall) {
        s.wall = new RenderTarget(c.gl, 2048, 1024, { format: 'rgba16f' });
        s.wall.bind();
        c.fullscreen(c.e.program('#define WALL_BAKE\n#include <arrow-of-time/caves>', 'cave-wall'));
        c.target.bind();
      }
      c.fullscreen(c.e.program('#include <arrow-of-time/caves>', 'cave'), {
        uWall: s.wall,
        uTorch: [keys(c.p, [[0, -0.6], [0.9, 0.63, 'inOutSine'], [1, 0.68]]), -0.16 + 0.056 * Math.sin(c.t * 1.3), 0.34],
      });
    },
  };
}

// ------------------------------------------------------------------ Earth at night
function nightEarth(): Shot<{ planet: Planet; cam: Camera; sky: Sprites }> {
  return {
    ...span('nightearth', { dIn: 0, dOut: 0 }),
    motionBlur: 2,
    async setup(e) {
      return {
        planet: new Planet(e, await loadEarth(e)),
        cam: new Camera({ fov: 48 }),
        sky: new Sprites(e, starSphere(rng(203), { count: 12000, brightness: 0.42 })),
      };
    },
    render(c, s) {
      // Fly north over the lit coast. The horizon rotates past the auroral oval.
      const t = c.p;
      const r = 1.255 - 0.057 * t;
      const lat = 0.23 + 0.165 * t;
      const pitch = Math.asin(1 / r) - lat - 0.115 + 0.049 * t;
      s.cam.set({
        pos: [0, r * Math.sin(lat), r * Math.cos(lat)],
        target: [0, r * Math.sin(lat) + Math.sin(pitch), r * Math.cos(lat) - Math.cos(pitch)],
        roll: -0.146 + 0.22 * t,
      });
      s.sky.draw(s.cam, c.time, {}, { sky: true });
      s.planet.draw(c, s.cam, {
        center: [0, 0, 0], radius: 1, yaw: -0.38 + 0.27 * t, spin: 0,
        sunDir: [0.45, 0.40 + 0.13 * t, -0.85], earth: 1, city: 6.9,
        clouds: 0.61, cloudT: 0.5, atmo: 0.76, atmoColor: [0.21, 0.52, 1.0],
      });
      c.gl.enable(c.gl.BLEND);
      c.gl.blendFunc(c.gl.ONE, c.gl.ONE);
      c.fullscreen(c.e.program('#include <arrow-of-time/airglow>', 'airglow'), s.cam.uniforms());
      c.gl.disable(c.gl.BLEND);
    },
  };
}

// ------------------------------------------------------------------ NOW: the pale blue dot
// The sunbeams are the epilogue's (end.ts), which comes back to this frame: Voyager's fan of
// scattered light, with the Earth in its brightest ray.
function now(): Shot<{ planet: Planet; cam: Camera; sky: Sprites; dot: Sprites }> {
  return {
    ...span('now', { dIn: 0, dOut: 1.2 }),
    async setup(e) {
      const maps = await loadEarth(e);
      const d = allocSprites(1);
      d.position.set([0, 0, 0]);
      d.color.set([0.35, 0.55, 1.0]);
      d.size[0] = 1;
      return {
        planet: new Planet(e, maps),
        cam: new Camera({ fov: 32, far: 1e7 }),
        sky: new Sprites(e, starSphere(rng(208), { count: 7000, brightness: 0.22 })),
        dot: new Sprites(e, d, { minPixels: 0.9 }),
      };
    },
    render(c, s) {
      const t = c.time - cues.now;
      // A slow pull-back: Earth shrinks to a single point of light.
      const dist = Math.exp(keys(t, [[0, Math.log(9)], [3.5, Math.log(260), 'inOutCubic'], [8.6, Math.log(1400), 'outSine']]));
      s.cam.set({ pos: [0.0, 0.0, dist], target: [0.0, 0.0, 0] });
      s.sky.draw(s.cam, c.time, {}, { sky: true });
      c.gl.enable(c.gl.BLEND);
      c.gl.blendFunc(c.gl.ONE, c.gl.ONE);
      c.fullscreen(c.e.program(PALE_BLUE_DOT, 'palebluedot'), { uAmt: prog(t, 0.8, 5.0, 'inOutSine'), uWarm: 0, uDot: 0, uDotPos: [0, 0] });
      c.gl.disable(c.gl.BLEND);
      const pxR = (1 / dist) / Math.tan((32 * Math.PI) / 360) * (c.height / 2);
      if (pxR > 1.2) {
        s.planet.draw(c, s.cam, {
          center: [0, 0, 0], radius: 1, yaw: 0.35, spin: 0, tilt: 0.25, sunDir: [-0.6, 0.25, 0.75], earth: 1,
          clouds: 0.45, cloudT: 1.2, atmo: 0.9, atmoColor: [0.3, 0.55, 1.0],
        });
      }
      // Point-source Earth once it is smaller than a couple of pixels (flux-conserving handover).
      const k = 1 - Math.min(1, Math.max(0, (pxR - 1.2) / 1.5));
      if (k > 0) s.dot.draw(s.cam, c.time, {}, { brightness: 2.4 * k, sizeScale: 1 });
    },
  };
}

export function humanShots(): Shot[] {
  return [mammals(), humans(), gaze(false), caves(), civilization(), ascent(), sputnik(), sputnikMoon(), moonLanding(), nightEarth(), now()];
}
