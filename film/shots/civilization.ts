// From the first harvest to the launch pad. A palm passes across the lens on the way
// into Uruk. After that, cut on the beat between landscapes and details of human hands.
// The time of each cut is the corresponding montage entry in timeline.json.
import '@fontsource/unifrakturmaguntia/400.css';
import { registerChunks, textureFromSource, type Engine, type Look, type Shot, type UniformValue, type Vec2, type Vec3 } from '@engine';
import { beat, cues } from '../lib';

registerChunks(import.meta.glob('../shaders/*.glsl', { query: '?raw', import: 'default', eager: true }) as Record<string, string>, 'arrow-of-time/');

type Card = { t: number; year: number; era: string; title: string };
const CARDS = (beat('civilization') as ReturnType<typeof beat> & { montage: Card[] }).montage;

interface Tableau {
  /** Shader chunk shaders/civ-<id>.glsl. */
  id: string;
  /** The sun in the picture and its elevation in degrees, t seconds after the card. */
  sun: (t: number) => { pos: Vec2; elev: number };
  /** Mid-ground drift, picture heights per second. */
  drift: number;
  /** Centre of the image and lens magnification over the move. */
  frame?: (t: number) => Vec3;
  /** Light shafts from the sun: amount and threshold (luminance). */
  rays?: [number, number];
  uniforms?: (t: number) => Record<string, UniformValue>;
  setup?: (e: Engine) => Promise<Record<string, UniformValue>>;
  /** Vertical camera (mid-ground units), t seconds after the card: a tilt up. */
  camY?: (t: number) => number;
}

/**
 * A completed leaf in the format of the Gutenberg Bible. Two columns
 * of blackletter and, in the space the printer left, a hand-painted initial.
 * Black ink has low red, red ink high red and low green, paper is white.
 */
async function bibleLeaf(e: Engine) {
  const font = '"UnifrakturMaguntia"';
  await document.fonts.load(`40px ${font}`);
  const W = 512, H = 724;
  const c = document.createElement('canvas');
  c.width = W * 4;
  c.height = H * 4;
  const g = c.getContext('2d')!;
  g.scale(4, 4);
  g.fillStyle = '#fff';
  g.fillRect(0, 0, W, H);
  const text =
    'n principio creavit deus celum et terram. Terra autem erat inanis et vacua: et tenebre erant super faciem abyssi: et spiritus domini ferebatur super aquas. Dixitque deus. Fiat lux. Et facta est lux. Et vidit deus lucem quod esset bona: et divisit lucem a tenebris. appellavitque lucem diem: et tenebras noctem. Factumque est vespere et mane dies unus. Dixit quoque deus. Fiat firmamentum in medio aquarum: et dividat aquas ab aquis.';
  const words = text.split(' ');
  const lines = 42, lineH = (H - 110) / lines, colW = (W - 130) / 2;
  g.font = `${lineH * 0.82}px ${font}`;
  let wi = 0;
  for (let col = 0; col < 2; col++) {
    const x0 = 55 + col * (colW + 20);
    for (let l = 0; l < lines; l++) {
      const indent = col === 0 && l < 7 ? 57 : 0;
      let line = '';
      while (g.measureText(line + words[wi % words.length] + ' ').width < colW - indent) line += words[wi++ % words.length] + ' ';
      g.fillStyle = '#000';
      g.fillText(line.trim(), x0 + indent, 60 + (l + 0.8) * lineH);
    }
  }
  // Rubrication belongs to a later pass by a different hand. A long
  // straight capital I and a vine occupy the reserved seven-line space.
  g.translate(78, 60);
  g.fillStyle = '#e00';
  g.fillRect(-5, 5, 10, 90);
  g.fillStyle = '#fff';
  g.fillRect(-3.7, 9, 1, 84);
  g.fillStyle = '#e00';
  g.beginPath();
  g.moveTo(-20,0); g.lineTo(23,0); g.lineTo(10,10); g.lineTo(-9,10);
  g.closePath(); g.fill();
  g.beginPath();
  g.moveTo(-5,87); g.bezierCurveTo(-6,98,-13,101,-21,102);
  g.lineTo(25,102); g.bezierCurveTo(8,99,6,97,5,86); g.fill();
  g.strokeStyle = '#c00';
  g.lineWidth = 1.1;
  for (const side of [1,-1]) {
    g.save();
    g.scale(side, 1);
    for (let row = 0; row < 3; row++) {
      const y = 12 + 26*row;
      g.beginPath();
      g.moveTo(4, y+26);
      g.bezierCurveTo(30,y+10,15,y-4,10,y+6);
      g.bezierCurveTo(7,y+12,20,y+14,14,y+6);
      g.stroke();
      g.beginPath();
      g.moveTo(10,y+21);
      g.quadraticCurveTo(13,y+16,23,y+16);
      g.quadraticCurveTo(22,y+22,10,y+21);
      g.moveTo(5,y+24);
      g.quadraticCurveTo(5,y+19,8,y+12);
      g.quadraticCurveTo(12,y+19,5,y+24);
      g.fill();
    }
    g.restore();
  }
  return { uPage: textureFromSource(e.gl, c, { filter: 'mipmap' }) };
}

/** How far the rocket has risen (mid-ground picture units): liftoff 1.3 s after ignition. */
export const liftOf = (time: number) => {
  const s = time - cues.launch - 1.3;
  return s > 0 ? 0.456 * s * s + 0.04 * s : 0;
};

/** The camera cranes up after the rocket, then on up into the cloud (cue clouds). */
const craneOf = (time: number) => 0.75 * liftOf(time) + 0.5 * smoother((time - cues.clouds + 0.5) / 0.45);

// Cycles bakes the daylight and ambient occlusion of the distant buildings.
// Position the result behind the animated street, smoke and atmosphere.
const skyline = (name: string) => async (e: Engine) => ({
  uCity: await e.texture('/assets/cities/' + name + '.png', { format: 'srgba8', filter: 'mipmap' }),
});

const TABLEAUX: Tableau[] = [
  // Around 9000 BCE: wheat at sunrise in the hills of the Fertile Crescent.
  { id: 'farming', drift: 0.034, rays: [0.5, 1.3], sun: (t) => ({ pos: [-0.12, -0.066 + 0.005 * t], elev: 0.3 + 0.5 * t }),
    frame: (t) => [0, -0.065, 1.23 + 0.05 * t] },
  { id: 'uruk', setup: skyline('uruk'), drift: 0.05, rays: [0.18, 1.4], sun: (t) => ({ pos: [-0.34, 0.054 + 0.004 * t], elev: 4.2 + 0.4 * t }),
    frame: (t) => [0.055, -0.04, 1.46 - 0.06 * t] },
  { id: 'writing', drift: 0, sun: () => ({ pos: [-1.25, 0.45], elev: 13 }) },
  { id: 'giza', drift: 0.075, rays: [0.45, 2.2], sun: () => ({ pos: [0.256, 0.123], elev: 2.1 }),
    frame: (t) => [0.024, 0.0, 1.33 - 0.045 * t] },
  { id: 'athens', setup: skyline('acropolis'), drift: 0.035, rays: [0.25, 1.8], sun: (t) => ({ pos: [0.48, 0.045 - 0.005 * t], elev: 2.6 - 0.3 * t }),
    frame: (t) => [-0.055, -0.029, 1.14 + t * 0.031] },
  { id: 'mainz', drift: 0, setup: bibleLeaf, sun: () => ({ pos: [0.16, -0.045], elev: 0.9 }) },
  { id: 'mill', drift: 0.114, sun: () => ({ pos: [0.55, -0.2], elev: -3.5 }),
    frame: (t) => [-0.13, -0.015, 2.4 - 0.24 * t] },
  { id: 'kittyhawk', drift: 0.07, sun: () => ({ pos: [0.37, 0.46], elev: 26 }),
    frame: (t) => [-0.045 + 0.078 * t, -0.054 + 0.012 * t, 1.27 + 0.045 * t] },
  // 1945: Trinity, before dawn in the New Mexico desert.
  { id: 'trinity', drift: 0.04, sun: () => ({ pos: [0.0, -1.0], elev: -17 }) },
  // 1957: the R-7 at night at Baikonur, lifting off with Sputnik (cue launch).
  {
    id: 'baikonur', drift: 0.03, sun: () => ({ pos: [1.2, -0.9], elev: -16 }),
    uniforms: (t) => {
      const time = CARDS[9].t + t;
      return { uIgnite: time - cues.launch, uLift: liftOf(time) };
    },
    // The camera cranes up after the rocket as it climbs, and into the cloud.
    camY: (t) => craneOf(CARDS[9].t + t),
  },
];

// Only the first change of era plays out in the camera, behind a passing date palm.
const X0 = 1.35;
const SEAM = CARDS[1].t - 0.15;
const CROSSING = 0.8;
const offset = (time: number) => (time - SEAM) / CROSSING + 0.5;

const smoother = (u: number) => {
  const x = Math.min(1, Math.max(0, u));
  return x * x * x * (x * (x * 6 - 15) + 10);
};

function camX(k: number, time: number): number {
  const drift = TABLEAUX[k].drift * (time - CARDS[k].t);
  return drift + (k < 2 ? 0.38 * (smoother(offset(time)) - k) : 0);
}

function onScreen(time: number): { parts: [number, number, number][]; wipe?: { x: number } } {
  const u = offset(time);
  if (u > 0 && u < 1) {
    const x = X0 * (1 - 2 * smoother(u));
    return { parts: [[0, -9, x], [1, x, 9]], wipe: { x } };
  }
  let k = 0;
  while (k + 1 < CARDS.length && time >= (k === 0 ? SEAM : CARDS[k + 1].t)) k++;
  return { parts: [[k, -9, 9]] };
}

const START = beat('civilization').start - 0.4;

/** Picture position (centred units) -> 0..1 frame coordinates. */
const toUv = (p: Vec2): Vec2 => [p[0] / (16 / 9) + 0.5, p[1] + 0.5];

/** The post look the tableaux ask for: light shafts from their sun. */
export function civilizationLook(time: number): Partial<Look> {
  if (time < START || time >= cues.clouds + 0.1) return {};
  const { parts, wipe } = onScreen(time);
  // During a wipe, the incoming tableau's shafts fade in as it takes over the frame.
  const [k0] = parts[0];
  const k = parts.length > 1 ? parts[1][0] : k0;
  const f = wipe ? smoother((X0 - wipe.x) / (2 * X0)) : 1;
  const amt = (TABLEAUX[k].rays?.[0] ?? 0) * f + (k !== k0 ? (TABLEAUX[k0].rays?.[0] ?? 0) * (1 - f) : 0);
  if (amt <= 0) return {};
  // The shafts come from whichever sun fills most of the frame.
  const src = f > 0.5 ? k : k0;
  const sun = TABLEAUX[src].sun(time - CARDS[src].t);
  const [x, y, z] = TABLEAUX[src].frame?.(time - CARDS[src].t) ?? [0, 0, 1];
  return { rays: amt, raysCenter: toUv([(sun.pos[0] - x) * z, (sun.pos[1] - y) * z]), raysThreshold: TABLEAUX[src].rays?.[1] ?? 1.2, raysDecay: 0.975, raysTint: [1.0, 0.85, 0.65] as Vec3 };
}

export function civilization(): Shot<{ fixed: Record<string, UniformValue>[] }> {
  return {
    id: 'civilization',
    start: START,
    end: cues.clouds + 0.1,
    fadeIn: 0.8,
    fadeOut: 0.4,
    cuts: CARDS.slice(2).map(card => card.t),
    motionBlur(time) {
      if (Math.abs(time - SEAM) < CROSSING / 2 + 0.05) return 6;
      return time > cues.launch + 1.2 ? 3 : 2;
    },
    async setup(e) {
      const fixed: Record<string, UniformValue>[] = [];
      for (const T of TABLEAUX) fixed.push((await T.setup?.(e)) ?? {});
      return { fixed };
    },
    render(c, s) {
      const { parts, wipe } = onScreen(c.time);
      for (const [k, lo, hi] of parts) {
        const T = TABLEAUX[k];
        const t = c.time - CARDS[k].t;
        const sun = T.sun(t);
        c.fullscreen(c.e.program(`#include <arrow-of-time/civ-${T.id}>`, `civ-${T.id}`), {
          ...s.fixed[k],
          uT: t,
          uFrame: T.frame?.(t) ?? [0, 0, 1],
          uCam: [camX(k, c.time), T.camY?.(t) ?? 0],
          uSun: sun.pos,
          uElev: sun.elev,
          uClip: [lo, hi],
          ...(T.uniforms?.(t) ?? {}),
        });
      }
      if (wipe) {
        const T = TABLEAUX[1];
        const sun = T.sun(c.time - CARDS[1].t);
        c.gl.enable(c.gl.BLEND);
        c.gl.blendFunc(c.gl.ONE, c.gl.ONE_MINUS_SRC_ALPHA);
        c.fullscreen(c.e.program('#include <arrow-of-time/civ-wipe>', 'civ-wipe'), {
          uX: wipe.x, uSun: sun.pos, uElev: sun.elev, uBlur: 9,
        });
        c.gl.disable(c.gl.BLEND);
      }
    },
  };
}
