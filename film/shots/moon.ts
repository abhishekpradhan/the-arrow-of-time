// Earth and Theia. SWIFT follows a grazing collision at mutual escape speed using WoMa
// initial conditions and ANEOS equations of state (tools/assets/giant_impact/README.md).
// Keep the molten planet as an opaque core. Resolve the sorted rock and iron parcels into
// a luminous surface, then draw the optically thin spray. Cut to a separate, illustrative
// time lapse in the co-rotating frame of the forming Moon.
import { Camera, Planet, Sprites, allocSprites, blackbody, hash1, planetLocal, prog, rng, setBlend, spline, starSphere, v3, type PlanetParams, type RenderTarget, type Shot, type ShotContext, type SpriteData, type Vec3 } from '@engine';
import META from '../../assets/giant-impact/impact.json';
import { beat, cues, span } from '../lib';

interface Impact {
  n: number;
  frames: number;
  /** Hours after first contact, per frame. */
  times: number[];
  pos: Int16Array;
  temp: Uint8Array;
  h: Uint8Array;
  kind: Uint8Array;
  grow: Uint8Array;
}

/** h code of a particle that has left the simulation box. */
const GONE = 255;

/** Decode assets/giant-impact (format: tools/assets/build_giant_impact.py). */
async function loadImpact(): Promise<Impact> {
  let buf = await (await fetch('/assets/giant-impact/impact.bin.gz')).arrayBuffer();
  const head = new Uint8Array(buf, 0, 2);
  if (head[0] === 0x1f && head[1] === 0x8b) {
    buf = await new Response(new Blob([buf]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
  }
  const b = new Uint8Array(buf);
  const { n, frames: f, times: T } = META;
  const N3 = n * 3;
  // Positions: zigzag varint residuals of a linear prediction from the two previous frames.
  // Int16Array stores wrap modulo 2^16, exactly like the encoder's wrap16.
  const pos = new Int16Array(f * N3);
  let o = 0;
  for (let k = 0; k < f; k++) {
    const rho = k >= 2 ? (T[k] - T[k - 1]) / (T[k - 1] - T[k - 2]) : 0;
    for (let i = k * N3, e = i + N3; i < e; i++) {
      let z = b[o++];
      if (z & 0x80) {
        const z1 = b[o++];
        z = (z & 0x7f) | ((z1 & 0x7f) << 7);
        if (z1 & 0x80) z |= b[o++] << 14;
      }
      const r = z & 1 ? -((z + 1) >> 1) : z >> 1;
      if (k === 0) pos[i] = r;
      else if (k === 1) pos[i] = pos[i - N3] + r;
      else {
        const q1 = pos[i - N3], q0 = pos[i - 2 * N3];
        pos[i] = q1 + Math.floor((q1 - q0) * rho + 0.5) + r;
      }
    }
  }
  if (o !== META.posBytes) throw new Error(`giant-impact: decoded ${o} position bytes, expected ${META.posBytes}`);
  // Temperature and smoothing-length codes: frame-to-frame differences (Uint8Array wraps mod 256).
  const plane = () => {
    const a = b.slice(o, o + f * n);
    o += f * n;
    for (let i = n; i < f * n; i++) a[i] = a[i] + a[i - n];
    return a;
  };
  const temp = plane();
  const h = plane();
  const kind = b.slice(o, o + n);
  const grow = b.slice(o + n, o + 2 * n);
  return { n, frames: f, times: T, pos, temp, h, kind, grow };
}

const decode = (code: number, lo: number, hi: number) => lo * Math.pow(hi / lo, code / 254);
const tempCode = (T: number) => (254 * Math.log(T / META.tempMin)) / Math.log(META.tempMax / META.tempMin);
/** Temperature code of 2600 K: above it, rock glows more than it reflects. */
const COOL_CODE = tempCode(2600);
/** The crust survives up to about 2300 K and is gone by 3200 K. */
const CRUST_LO = tempCode(2300), CRUST_HI = tempCode(3200);

/**
 * A lava-crust pattern painted on the parcels where they start, like the planets' look: plates
 * of cooled crust (0) between glowing cracks (1), a quarter of a body's radius across. It is
 * carried with the material, so the crust stretches and tears with it; shock heating melts it
 * (drawSim).
 */
function crustPattern(d: Impact): Float32Array {
  const q = META.posScale, c0 = META.theiaCentre[0];
  const out = new Float32Array(d.n);
  for (let i = 0; i < d.n; i++) {
    const theia = (d.kind[i] & 1) === 1;
    const k = 4 / (theia ? 0.566 : 1);
    const x = (d.pos[i * 3] * q - (theia ? c0[0] : 0)) * k;
    const y = (d.pos[i * 3 + 1] * q - (theia ? c0[1] : 0)) * k;
    const z = (d.pos[i * 3 + 2] * q - (theia ? c0[2] : 0)) * k;
    // Worley F2 - F1: small along the borders between cells.
    const ix = Math.floor(x), iy = Math.floor(y), iz = Math.floor(z);
    let f1 = 9, f2 = 9;
    for (let a = -1; a <= 1; a++) {
      for (let b = -1; b <= 1; b++) {
        for (let c = -1; c <= 1; c++) {
          const h = ((ix + a) * 73856093) ^ ((iy + b) * 19349663) ^ ((iz + c) * 83492791);
          const f = Math.hypot(ix + a + hash1(h) - x, iy + b + hash1(h + 1) - y, iz + c + hash1(h + 2) - z);
          if (f < f1) [f1, f2] = [f, f1];
          else if (f < f2) f2 = f;
        }
      }
    }
    out[i] = 1 - prog(f2 - f1, 0.04, 0.16);
  }
  return out;
}

/**
 * Emission per temperature code, from knots of (parcel temperature K, colour temperature K,
 * brightness). An optically thick hot body glows at the temperature of its cooler photosphere,
 * so colour and brightness climb far more slowly than the parcel temperature: 2000 K melt glows
 * a deep orange like the magma between the Earth's crust plates, hotter debris is orange, and
 * only the shock front runs white.
 */
const RAMP: [number, number, number][] = [
  [1500, 1300, 0], [2000, 1750, 0.1], [2600, 2050, 0.22], [3500, 2350, 0.3], [5000, 2600, 0.38],
  [8000, 3000, 0.5], [15000, 4000, 0.9], [30000, 5500, 1.8], [60000, 7000, 2.6],
];
const GLOW = (() => {
  const out = new Float32Array(256 * 3);
  for (let i = 0; i < 256; i++) {
    const T = decode(i, META.tempMin, META.tempMax);
    let j = 0;
    while (j < RAMP.length - 2 && RAMP[j + 1][0] < T) j++;
    const [t0, c0, l0] = RAMP[j], [t1, c1, l1] = RAMP[j + 1];
    const f = Math.min(1, Math.max(0, Math.log(T / t0) / Math.log(t1 / t0)));
    const c = blackbody(c0 + (c1 - c0) * f);
    const y = 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2] || 1;
    const L = l0 + (l1 - l0) * f;
    out.set([(c[0] / y) * L, (c[1] / y) * L, (c[2] / y) * L], i * 3);
  }
  return out;
})();

/**
 * Simulation -> film axes. The orbit lies in the simulation's xy plane with its angular momentum
 * along +z, which becomes the film's up (+y), so the Earth still turns the way it does today.
 * Theia arrives from -x and strikes the face turned to the camera.
 */
function toWorld(sx: number, sy: number, sz: number): Vec3 {
  return [-sx, sz, sy];
}

/** G (M_Earth + M_Theia) in Earth radii cubed per hour squared: 4.06e14 m^3/s^2. */
const GM = 20.34;
const APPROACH_STEP = 0.01;

/**
 * Theia's centre before the simulation's first frame (0.8 h before contact): its orbit traced
 * back from the first three frames (simulation axes, one point per APPROACH_STEP hours).
 */
const APPROACH = (() => {
  const C = META.theiaCentre, dt = META.times[1] - META.times[0];
  const s = [C[0][0], C[0][1], (-3 * C[0][0] + 4 * C[1][0] - C[2][0]) / (2 * dt), (-3 * C[0][1] + 4 * C[1][1] - C[2][1]) / (2 * dt)];
  const f = (v: number[]) => {
    const r3 = Math.hypot(v[0], v[1]) ** 3;
    return [v[2], v[3], (-GM * v[0]) / r3, (-GM * v[1]) / r3];
  };
  const out: [number, number][] = [[s[0], s[1]]];
  const h = -APPROACH_STEP;
  for (let k = 0; k < 300; k++) {
    // Classic Runge-Kutta, backwards in time.
    const k1 = f(s);
    const k2 = f(s.map((v, j) => v + 0.5 * h * k1[j]));
    const k3 = f(s.map((v, j) => v + 0.5 * h * k2[j]));
    const k4 = f(s.map((v, j) => v + h * k3[j]));
    for (let j = 0; j < 4; j++) s[j] += (h / 6) * (k1[j] + 2 * k2[j] + 2 * k3[j] + k4[j]);
    out.push([s[0], s[1]]);
  }
  return out;
})();

/** Theia's centre (world) at a time in hours after first contact, while it is still a planet. */
function theiaAt(hours: number): Vec3 {
  const T = META.times, C = META.theiaCentre;
  if (hours <= T[0]) {
    const f = Math.min((T[0] - hours) / APPROACH_STEP, APPROACH.length - 1.001);
    const k = Math.floor(f), u = f - k, a = APPROACH[k], b = APPROACH[k + 1];
    return toWorld(a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, 0);
  }
  let k = 0;
  while (k < T.length - 2 && T[k + 1] <= hours) k++;
  // Catmull-Rom through the frames on either side, like the parcels.
  const k0 = Math.max(0, k - 1), k2 = k + 1, k3 = Math.min(T.length - 1, k + 2);
  const dt = T[k2] - T[k], u = Math.min(1, (hours - T[k]) / dt);
  const u2 = u * u, u3 = u2 * u;
  const m0 = dt / (T[k2] - T[k0] || 1), m1 = dt / (T[k3] - T[k] || 1);
  const p = [0, 1, 2].map((j) => (2 * u3 - 3 * u2 + 1) * C[k][j] + (u3 - 2 * u2 + u) * (C[k2][j] - C[k0][j]) * m0 + (3 * u2 - 2 * u3) * C[k2][j] + (u3 - u2) * (C[k3][j] - C[k][j]) * m1);
  return toWorld(p[0], p[1], p[2]);
}

/**
 * Film time -> hours after first contact: Theia falls in on its orbit, time slows through each
 * impact and runs faster as the disk settles.
 */
function simHours(time: number): number {
  const { theia, theiaReturn: ret, moonBorn: born } = cues;
  return spline(time, [
    [theia - 3.6, -1.6],
    [theia - 2.3, -0.75],
    [theia, 0],
    [theia + 1.7, 1.1],
    [theia + 3.1, 3.2],
    [ret - 0.6, 5.5],
    [ret, 6.1],
    [ret + 1.5, 9.0],
    [born - 0.6, 13.0],
    [born + 0.7, 19.0],
  ]);
}

// Swing up over the orbital plane. Track the remnant right, then back across
// the face of Earth. The camera needs to lead the material at apogee.
function frame(cam: Camera, time: number) {
  const { theia, theiaReturn: ret } = cues;
  const disk = beat('accretion').start;
  const t0 = beat('earth').start - 1, hold = theia - 3.2;
  const az = spline(time, [[t0, -0.46], [hold, -0.095], [theia, 0.02], [ret, 0.25], [disk, 0.4]]);
  const el = spline(time, [[t0, 0.052], [hold, 0.056], [theia, 0.3], [theia + 2, 0.46], [ret, 0.79], [disk, 0.92]]);
  const dist = spline(time, [[t0, 1.84], [hold, 2.52], [theia - 1.4, 4.19], [theia, 6.25], [theia + 2.7, 10.95], [ret, 8.9], [ret + 0.95, 12.7], [disk, 14.4]]);
  const panX = spline(time, [[t0, -0.365], [hold, -0.325], [theia, -0.06], [theia + 2.22, 0.15], [ret - 0.38, -0.092], [disk, 0.08]]);
  const panY = spline(time, [[t0, 0.426], [hold, 0.188], [theia, -0.02], [theia + 2.5, -0.05], [theia + 3.75, 0.045], [ret, -0.07], [ret + 0.74, -0.11], [disk, 0.006]]);
  const fov = spline(time, [[t0, 32], [hold, 32], [theia, 36]]);
  cam.set({ pos: [Math.sin(az) * dist * Math.cos(el), dist * Math.sin(el), Math.cos(az) * dist * Math.cos(el)],
    target: [0, 0, 0], fov, roll: -0.17 * prog(time, hold, ret) });
  cam.pan(panX * dist, panY * dist);
}

/** Direction to the Sun (world). */
const SUN: Vec3 = v3.norm([-0.7, 0.3, 0.6]);

/**
 * Premultiplied emission and absorption: opacity 1 - exp(-tau), tau (x.x) Gaussian over the
 * sprite; x.y fades the whole sprite (parcels half hidden by the Earth, Theia's hand-over).
 */
const SHADE = `
uniform float uSpray;
vec4 shade(vec2 q, vec3 col, vec4 x) {
  float g = exp(-0.5 * dot(q, q));
  if (uSpray > 0.0) {
    vec3 hot = vec3(3.5, 1.26, 0.31) + 1.6 * col;
    return vec4(hot * (x.z * x.y * (0.06 + 2.0 * x.w) * g), 0.0);
  }
  float a = 1.0 - exp(-x.x * g);
  return vec4(col * vec3(1.0,0.62,0.34) * a, a) * x.y;
}`;

/**
 * The two impacts, where the shocked vapour flares (world directions of the hottest parcels in
 * the simulation just after each contact) and how strongly.
 */
const IMPACTS: { cue: 'theia' | 'theiaReturn'; dir: Vec3; amp: number }[] = [
  { cue: 'theia', dir: [-0.77, 0, 0.64], amp: 1 },
  { cue: 'theiaReturn', dir: [-0.91, 0, 0.41], amp: 0.55 },
];

/** Small impacts battering the magma ocean before Theia: [local direction, age] (Planet.impacts). */
function bombardment(time: number): [number, number, number, number][] {
  const r = rng(11);
  const list: [number, number, number, number][] = [];
  for (let k = 0; k < 40; k++) {
    const t0 = beat('earth').start - 1 + k / 1.6 + r.range(-0.3, 0.3);
    const dir = r.onSphere();
    // Prefer the visible hemisphere (+z faces the camera in local coordinates at yaw 0).
    const d: Vec3 = [dir[0], dir[1] * 0.8, Math.abs(dir[2]) * 0.8 + 0.3];
    const age = time - t0;
    if (age >= 0 && age < 5 && t0 < cues.theia - 4.5) list.push([d[0], d[1], d[2], age]);
  }
  return list.slice(-6);
}

/**
 * The Earth through the whole sequence: a magma ocean with a thin, broken crust, re-melted by
 * the impact. `scars` adds the glowing shock-heated regions of the two impacts.
 */
function earthParams(time: number, scars: boolean): PlanetParams {
  const { theia, moonBorn: born } = cues;
  const oceans = beat('oceans').start;
  const spin = time * 0.05, tilt = 0.3;
  const impacts = bombardment(time);
  if (scars) {
    for (const { cue, dir, amp } of IMPACTS) {
      const age = time - cues[cue];
      // Fixed to the surface where it struck, so it turns with the planet.
      const q = planetLocal({ spin: cues[cue] * 0.05, tilt }, dir);
      if (age >= 0) impacts.push([...v3.scale(q, 6 * amp), age] as [number, number, number, number]);
    }
  }
  const warm = prog(time, theia - 1, born);
  return {
    center: [0, 0, 0], radius: 1, spin, tilt, sunDir: SUN, seed: 3, lava: 1,
    sunColor: [1.3 + 0.3 * warm, 1.2 + 0.35 * warm, 1.05 + 0.4 * warm],
    crust: spline(time, [[beat('earth').start - 1, 0.25], [theia - 1, 0.55], [theia + 1.5, 0.12], [born, 0.25], [oceans, 0.6]]),
    atmo: spline(time, [[theia, 0.45], [theia + 1, 0.8], [born, 0.6]]),
    atmoColor: [1, 0.29, 0.12],
    relief: 1.35,
    haze: 0.025,
    hazeColor: [0.6, 0.3, 0.15],
    nightGlow: spline(time, [[theia, 0.18], [theia + 1, 0.74], [born, 0.38]]),
    impacts,
    depthTest: true,
  };
}

interface SimState {
  data: Impact;
  crack: Float32Array;
  earth: Planet;
  theia: Planet;
  sph: Sprites;
  melt: RenderTarget;
  flash: Sprites;
  flashData: SpriteData;
  cam: Camera;
  sky: Sprites;
  world: Float32Array;
  depth: Float32Array;
  vis: Float32Array;
  index: Uint32Array;
  out: { position: Float32Array; color: Float32Array; size: Float32Array; extra: Float32Array };
}

/** The molten Earth ('earth' beat), Theia's approach and the impact, up to the young Moon. */
export function giantImpact(): Shot<SimState> {
  return {
    ...span('earth', { dIn: 1.0 }),
    end: beat('accretion').start,
    fadeOut: 0,
    // The spray moves fast: two samples streak the sparks instead of strobing them.
    motionBlur: 2,
    async setup(e) {
      const data = await loadImpact();
      const n = data.n;
      const buf = allocSprites(n);
      const flashData = allocSprites(IMPACTS.length * 2);
      return {
        data,
        crack: crustPattern(data),
        earth: new Planet(e),
        theia: new Planet(e),
        melt: e.target({ format: 'rgba16f' }),
        sph: new Sprites(e, buf, { shade: SHADE, minPixels: 0.7, extent: 3 }),
        flash: new Sprites(e, flashData, { minPixels: 1, maxPixels: 700 }),
        flashData,
        cam: new Camera({ fov: 36, far: 500 }),
        sky: new Sprites(e, starSphere(rng(100), { count: 8000, brightness: 0.35 })),
        world: new Float32Array(n * 3),
        depth: new Float32Array(n),
        vis: new Float32Array(n),
        index: new Uint32Array(n),
        out: { position: buf.position, color: buf.color, size: buf.size, extra: buf.extra! },
      };
    },
    render(c, s) {
      frame(s.cam, c.time);
      s.sky.draw(s.cam, c.time, {}, { sky: true });
      const hours = simHours(c.time);
      s.earth.draw(c, s.cam, earthParams(c.time, true));
      // Theia is a planet until first contact, then hands over to its simulated parcels under
      // the flash.
      const solid = 1 - prog(hours, 0.015, 0.115);
      if (solid > 0) {
        s.theia.draw(c, s.cam, {
          center: theiaAt(hours), radius: 0.6, spin: c.time * 0.1, tilt: 0.5, sunDir: SUN, seed: 7, lava: 1, crust: 0.7,
          atmo: 0.35, atmoColor: [0.9, 0.45, 0.2], nightGlow: 1, opacity: solid, depthTest: true,
        });
      }
      if (hours > -0.04) drawSim(c, s, hours);
      // Each contact flares: a white-hot core that fades fast inside a wider orange glow.
      const F = s.flashData;
      IMPACTS.forEach(({ cue, dir, amp }, j) => {
        const age = c.time - cues[cue];
        const on = age < 0 ? 0 : amp;
        const p = v3.scale(v3.norm(dir), 1.02);
        F.position.set(p, j * 6);
        F.position.set(p, j * 6 + 3);
        const hot = on * Math.exp(-age * 4.5), warm = on * Math.exp(-age * 1.8);
        F.color.set([12 * hot, 8.6 * hot, 5.8 * hot], j * 6);
        F.color.set([0.7 * warm, 0.32 * warm, 0.1 * warm], j * 6 + 3);
        F.size[j * 2] = 0.18 + 0.13 * Math.max(0, Math.min(age, 1));
        F.size[j * 2 + 1] = 0.5 + 0.33 * Math.max(0, Math.min(age, 1.5));
      });
      s.flash.update(F);
      s.flash.draw(s.cam, c.time, {}, { blend: 'add' });
    },
  };
}

function drawSim(c: ShotContext, s: SimState, hours: number) {
  const D = s.data, T = D.times, n = D.n;
  let k = 0;
  while (k < D.frames - 2 && T[k + 1] <= hours) k++;
  const k0 = Math.max(0, k - 1), k2 = Math.min(D.frames - 1, k + 1), k3 = Math.min(D.frames - 1, k + 2);
  const dt = Math.max(1e-6, T[k2] - T[k]);
  const u = Math.min(1, Math.max(0, (hours - T[k]) / dt));
  // Cubic Hermite with Catmull-Rom tangents on the uneven frame times.
  const u2 = u * u, u3 = u2 * u;
  const h00 = 2 * u3 - 3 * u2 + 1, h10 = u3 - 2 * u2 + u, h01 = 3 * u2 - 2 * u3, h11 = u3 - u2;
  const m0 = dt / Math.max(1e-6, T[k2] - T[k0]), m1 = dt / Math.max(1e-6, T[k3] - T[k]);
  const P = D.pos, q = META.posScale, H = D.h;
  const { fwd } = s.cam.basis();
  const cp = s.cam.pos;
  const cc = cp[0] * cp[0] + cp[1] * cp[1] + cp[2] * cp[2];
  const W = s.world;
  // Theia's centre, for sunlight on it while it is still a planet.
  const tc = theiaAt(hours);
  const theiaLit = 1 - prog(hours, -0.05, 0.6);
  const theiaIn = prog(hours, 0.005, 0.095);
  let live = 0;
  for (let i = 0; i < n; i++) {
    if (H[k * n + i] === GONE || H[k2 * n + i] === GONE) continue;
    const a0 = (k0 * n + i) * 3, a1 = (k * n + i) * 3, a2 = (k2 * n + i) * 3, a3 = (k3 * n + i) * 3;
    const lin0 = H[k0 * n + i] === GONE, lin1 = H[k3 * n + i] === GONE;
    let x = 0, y = 0, z = 0;
    for (let j = 0; j < 3; j++) {
      const p1 = P[a1 + j], p2 = P[a2 + j];
      const t0 = lin0 ? p2 - p1 : (p2 - P[a0 + j]) * m0;
      const t1 = lin1 ? p2 - p1 : (P[a3 + j] - p1) * m1;
      const v = (h00 * p1 + h10 * t0 + h01 * p2 + h11 * t1) * q;
      // toWorld(): film x = -sim x, y = sim z, z = sim y.
      if (j === 0) x = -v;
      else if (j === 1) z = v;
      else y = v;
    }
    // The Earth is the planet drawn beneath, radius 1 at the origin: parcels inside it or behind
    // it are hidden, softly over their last 0.06 Earth radii (r in front of the limb, the ray's
    // closest approach to the centre behind it).
    const dx = x - cp[0], dy = y - cp[1], dz = z - cp[2];
    const L = Math.hypot(dx, dy, dz);
    const along = -(cp[0] * dx + cp[1] * dy + cp[2] * dz) / L;
    const clear = L < along ? Math.hypot(x, y, z) : Math.sqrt(Math.max(0, cc - along * along));
    const vis = prog(clear, 1, 1.06) * ((D.kind[i] & 1) === 1 ? theiaIn : 1);
    if (vis < 0.004) continue;
    W[i * 3] = x;
    W[i * 3 + 1] = y;
    W[i * 3 + 2] = z;
    s.vis[i] = vis;
    s.depth[i] = dx * fwd[0] + dy * fwd[1] + dz * fwd[2];
    s.index[live++] = i;
  }
  // Back to front.
  const order = s.index.subarray(0, live);
  const depth = s.depth;
  order.sort((a, b) => depth[b] - depth[a]);

  const O = s.out;
  const sigRef = 0.023; // sprite sigma of a full-resolution parcel inside the planets (Earth radii)
  const vx = -fwd[0], vy = -fwd[1], vz = -fwd[2];
  for (let r = 0; r < live; r++) {
    const i = order[r];
    const x = W[i * 3], y = W[i * 3 + 1], z = W[i * 3 + 2];
    O.position[r * 3] = x;
    O.position[r * 3 + 1] = y;
    O.position[r * 3 + 2] = z;
    const tcode = D.temp[k * n + i] + (D.temp[k2 * n + i] - D.temp[k * n + i]) * u;
    const ti = Math.min(254, Math.round(tcode)) * 3;
    const hh = decode(H[k * n + i] + (H[k2 * n + i] - H[k * n + i]) * u, META.hMin, META.hMax);
    const grow = D.grow[i] / 32;
    // Theia's parcels, while it holds together, are shaded as a planet: sunlit rock, and hot
    // glow that darkens towards the limb. The Earth's parcels are loose above its surface: they
    // just glow.
    const onTheia = (D.kind[i] & 1) === 1 && theiaLit > 0;
    const dx = x - tc[0], dy = y - tc[1], dz = z - tc[2];
    const dl = Math.hypot(dx, dy, dz) || 1;
    const nx = dx / dl, ny = dy / dl, nz = dz / dl;
    const body = onTheia ? theiaLit * (1 - prog(dl, 0.65, 1.0)) : 0;
    const sun = Math.max(0, nx * SUN[0] + ny * SUN[1] + nz * SUN[2]);
    const mu = Math.abs(nx * vx + ny * vy + nz * vz);
    const limb = 1 - body * (0.6 - 0.6 * mu);
    // Reflected sunlight matters only while the rock is cool; glowing melt outshines it.
    const cool = 1 - Math.min(1, Math.max(0, (tcode - COOL_CODE) / 20));
    const rock = 0.3 * cool * (0.2 + 0.8 * body * sun);
    // Sprite: a Gaussian as wide as the parcel's smoothing length (wider when thinned out), with
    // the parcel's mass spread over it as optical depth, so neighbours merge into a continuous
    // fluid. Parcels at the smoothing-length cap are unresolved, isolated droplets: small, soft
    // sparks.
    const spark = prog(hh, 0.074, 0.107);
    const rr = Math.hypot(x, y, z);
    const veil = spark * (1 - prog(rr, 1.3, 2.3));
    // Once the first shock has passed, what hangs just above the Earth is that envelope too:
    // thin enough to see the magma ocean through.
    const envelope = (1 - prog(rr, 1.15, 1.7)) * prog(hours, 0.8, 2.5);
    // Theia's cool melt keeps its crust: dark plates between bright cracks.
    const crust = (D.kind[i] & 1) === 1 ? 1 - Math.min(1, Math.max(0, (tcode - CRUST_LO) / (CRUST_HI - CRUST_LO))) : 0;
    const glow = limb * (1 - 0.12 * spark - 0.4 * veil) * (1 + crust * (4 * s.crack[i] - 0.85));
    O.color[r * 3] = GLOW[ti] * glow + rock * 0.6;
    O.color[r * 3 + 1] = GLOW[ti + 1] * glow + rock * 0.45;
    O.color[r * 3 + 2] = GLOW[ti + 2] * glow + rock * 0.32;
    // Isolated droplets vary in size (a hash per parcel), so the spray is embers of every size
    // rather than confetti; the fluid's parcels are drawn wider and thinner so they merge.
    const jit = hash1(i * 7 + 3);
    const bulk = Math.max(0.012, Math.min(0.072, 0.55 * hh * grow));
    const sig = bulk + spark * (0.004 + 0.008 * jit * jit + 0.019 * veil - bulk);
    const tau = Math.min(2.4, 1.25 * grow ** 3 * (sigRef / bulk) ** 2);
    O.size[r] = sig;
    O.extra[r * 4] = (tau + spark * ((0.38 + 0.42 * jit) * (1 - 0.76 * veil) - tau)) * (1 - 0.88 * envelope);
    O.extra[r * 4 + 1] = s.vis[i];
    O.extra[r * 4 + 2] = spark * (1 - 0.89 * veil);
    O.extra[r * 4 + 3] = jit ** 5;
  }
  s.sph.update(O);
  s.melt.clear(0, 0, 0, 0);
  s.sph.draw(s.cam, c.time, { uSpray: 0 }, { blend: 'premul', count: live });
  c.target.bind();
  const focus = s.cam.project(v3.scale(tc, theiaLit));
  setBlend(c.gl, 'premul');
  c.fullscreen(c.e.program('#include <arrow-of-time/ejecta>', 'ejecta'), {
    uMelt: s.melt, uAt: [focus.x, focus.y], uAge: c.time - cues.theia,
  });
  setBlend(c.gl, 'none');
  s.sph.draw(s.cam, c.time, { uSpray: 1 }, { blend: 'add', sizeScale: 0.29, count: live });
}

// The new satellite stays in view while we pull back. The final position,
// angular size and lighting carry into the storm seen from the ground.
const MOON: Vec3 = [1.985, 0, 3.185];

// Debris orbits prograde, faster in the inner disk. Near the forming Moon,
// a second population of fragments falls in on curved paths at staggered times.
const ORBITS = `
uniform vec3 uMoon;
uniform float uGrow, uClear, uRadius;
vec3 animate(vec3 p, vec4 x, inout vec3 col, inout float size) {
  if (x.w > 0.0) {
    float f = smoothstep(x.y, x.z, uTime);
    float a = p.y + (1.0 + 0.4*f)*uTime*x.x;
    vec3 d = vec3(p.x*sin(a), p.z*cos(a+0.4), p.x*cos(a));
    vec3 q = uMoon + d*(1.0-f*f);
    col *= (0.24 + 2.6*f*f) * smoothstep(0.13,0.56,p.x);
    return q;
  }
  float a = p.y + uTime*(1.6/(p.x*sqrt(p.x)) - 0.214);
  vec3 q = vec3(p.x*sin(a), p.z*cos(a+x.z), p.x*cos(a));
  float clear = length(q-uMoon);
  col *= mix(1.0,smoothstep(uRadius,1.0,clear),uGrow) * (1.0 - 0.97*uClear);
  col *= 0.65 + 0.35*cos(x.x + uTime*x.y);
  return q;
}`;

function fragments(): SpriteData {
  const random = rng(463);
  const particles = allocSprites(32500);
  const duration = cues.moonBorn - beat('accretion').start;
  for (let i = 0; i < particles.size.length; ++i) {
    const local = i < 3500;
    const rad = local ? random.range(0.2, 1.4) : random.range(1.16, 4.35);
    particles.position.set([rad, random.range(0, 2 * Math.PI), random.gauss() * (local ? 0.14 : 0.075)], 3 * i);
    if (local) {
      const end = random.range(0.18, 1.2) * duration;
      particles.extra!.set([random.range(0.44, 1.26), end - random.range(0.65, 1.4), end, 1], 4 * i);
    } else {
      particles.extra!.set([random.range(0, 6.28), random.range(1, 5), random.range(0, 6.28), 0], 4 * i);
    }
    const b = 0.2 + 5.7 * random.next() ** 5;
    particles.color.set([b, 0.39 * b, 0.11 * b], i * 3);
    particles.size[i] = (local ? 0.75 : 1) * (0.00065 + 0.0043 * random.next() ** 5);
  }
  return particles;
}

export function youngMoon(): Shot<{ cam: Camera; sky: Sprites; earth: Planet; moon: Planet; fragments: Sprites }> {
  return {
    ...span('accretion', { dOut: 0, dIn: 0 }),
    motionBlur: 4,
    setup: (e) => ({
      cam: new Camera({ fov: 34, far: 500 }),
      sky: new Sprites(e, starSphere(rng(100), { count: 8000, brightness: 0.35 })),
      earth: new Planet(e),
      moon: new Planet(e),
      fragments: new Sprites(e, fragments(), { animate: ORBITS, minPixels: 0.65 }),
    }),
    render(c, s) {
      const grow = prog(c.time, beat('accretion').start, cues.moonBorn, 'inOutSine');
      const clear = prog(c.time, beat('accretion').start + 0.5, beat('oceans').start, 'inOutSine');
      const radius = 0.27 * Math.cbrt(0.014 + 0.986 * grow ** 1.5);
      const k = Math.sin(Math.PI * 0.5 * c.p);
      // Keep the lens below the plane, gradually rising towards it.
      // Compose the Moon in camera coordinates to land precisely on the next shot.
      const el = -0.165 + 0.137 * k;
      const fwd: Vec3 = [0, -Math.sin(el), -Math.cos(el)];
      const up: Vec3 = [0, Math.cos(el), -Math.sin(el)];
      const depth = 3.71 + 0.58*k;
      const target = v3.sub(v3.sub(MOON, v3.scale(up, 0.35 - 0.181*k)), [0.51 + 0.201*k,0,0]);
      s.cam.set({ pos: v3.sub(target,v3.scale(fwd, depth)), target, roll: -0.122 });
      s.sky.draw(s.cam, c.time, {}, { sky: true });
      s.earth.draw(c, s.cam, earthParams(c.time, false));
      s.moon.draw(c, s.cam, { center: MOON, radius, spin: 2.4 + c.t * 0.23, sunDir: SUN,
        seed: 41, lava: 1 - 0.91 * clear, crust: 0.16 + 0.72 * clear, nightGlow: 1.1 - 0.94 * clear, relief: 1.3,
        sunColor: [4.6, 4, 3.45], depthTest: true });
      const disk = { uMoon: MOON, uGrow: grow, uClear: clear, uRadius: radius };
      setBlend(c.gl, 'premul');
      c.fullscreen(c.e.program('#include <arrow-of-time/lunar-disk>', 'lunar-disk'), { ...s.cam.uniforms(), ...disk });
      setBlend(c.gl, 'none');
      s.fragments.draw(s.cam, c.t, disk, { depthTest: true });
    },
  };
}
