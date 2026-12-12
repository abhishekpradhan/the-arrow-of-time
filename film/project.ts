// THE ARROW OF TIME: the history and future of everything, from the first instant to the last.
import '@fontsource/cinzel/500.css';
import '@fontsource/jost/400.css';
import '@fontsource/cormorant-garamond/400-italic.css';
import '@fontsource/cormorant-garamond/500-italic.css';
import { defineProject, envelope, keys, shake, type Look, type Vec3 } from '@engine';
import T from './timeline.json';
import { beat, cues } from './lib';
import { buildText, montageCard, cardTiming, placeOf, scrimFor, type Beat } from './text';
import { universeLook, universeShots } from './shots/universe';
import { dawnLook, dawnShots } from './shots/dawn';
import { sunLook, sunShots } from './shots/sun';
import { lifeShots } from './shots/life';
import { humanShots, mammalsLook } from './shots/human';
import { futureLook, futureShots } from './shots/future';
import { endLook } from './shots/end';
import { civilizationLook } from './shots/civilization';
import { sunriseLook } from './shots/sputnik';

const shots = [...universeShots(), ...dawnShots(), ...sunShots(), ...lifeShots(), ...humanShots(), ...futureShots()];

/**
 * Caption scrim: fades in behind chapter cards so text stays legible over busy imagery, and
 * sits wherever the beat's layout puts the card.
 */
function scrimAt(t: number): Pick<Look, 'scrim' | 'scrimCenter' | 'scrimRadius'> {
  for (const b of T.beats as Beat[]) {
    if (b.card !== 'chapter' && b.card !== 'montage') continue;
    if (t < b.start || t >= b.end) continue;
    let { start, end, fade } = cardTiming(b);
    let layout = b.layout;
    if (b.montage) {
      const next = b.montage.findIndex(m => m.t > t);
      const i = (next < 0 ? b.montage.length : next) - 1;
      if (i < 0) continue;
      const card = montageCard(b, i);
      if (!card) continue;
      ({ start, end, fade } = cardTiming(card));
      layout = card.layout;
    }
    const sc = scrimFor(placeOf(layout));
    return { scrim: 0.82 * envelope(t, start, end, fade, fade), scrimCenter: sc.center, scrimRadius: sc.radius };
  }
  return { scrim: 0, scrimCenter: [0.5, 1.0], scrimRadius: [1.1, 0.42] };
}

const pulse = (t: number, t0: number, amp: number, decay: number) => (t >= t0 ? amp * Math.exp(-(t - t0) * decay) : 0);

/** White-out flashes (display space): only the Big Bang truly blinds; other hits use exposure. */
function flashAt(t: number) {
  return pulse(t, cues.bang, 0.84, 8.2);
}

/** The Trinity flash: the montage card for the atom. */
const TRINITY = (beat('civilization') as { montage?: { t: number; title: string }[] }).montage!.find((m) => m.title === 'The Atom')!.t;

/** Exposure kicks (EV) for impacts and ignitions. */
function exposureAt(t: number) {
  return (
    pulse(t, cues.supernova, 0.6, 2.5) + pulse(t, cues.sunIgnite, 0.7, 2.0) + pulse(t, cues.theia, 0.5, 2.4) +
    pulse(t, TRINITY, 1.2, 5.0) +
    pulse(t, cues.theiaReturn, 0.3, 2.4) +
    pulse(t, cues.asteroidImpact, 1.0, 2.2) + pulse(t, cues.lastFlash, 1.5, 1.2) +
    pulse(t, cues.orbitalDawn, 0.3, 1.2)
  );
}

function shakeAt(t: number): [number, number] {
  const hits: [number, number][] = [
    [cues.bang, 14],
    [cues.theia, 7],
    [cues.theiaReturn, 3],
    [cues.asteroidImpact, 12],
  ];
  let x = 0, y = 0;
  for (const [t0, a] of hits) {
    x += shake(t, t0, a, 2.2, 16, 1);
    y += shake(t, t0, a, 2.2, 16, 2);
  }
  return [x, y];
}

/** Per-act colour grade: gentle split-toning, with colour draining from the universe near the end. */
function grade(t: number): Partial<Look> {
  // Carry the colour of the outgoing light through each dissolve. Keep
  // the lunar whites neutral, and bring back the firelight on the final chord.
  const warmth = keys(t, [
    [cues.firstTick, 0], [cues.riserStart, 0], [cues.bang, 0.6, 'inOutSine'],
    [cues.cmbClear, 0.55], [beat('darkages').start, 0, 'inOutSine'],
    [cues.milkyWayReveal, 0], [cues.sunIgnite, 0.95, 'inOutSine'],
    [cues.moonBorn, 0.95], [beat('life').start, 0, 'inOutSine'],
    [beat('land').start - 1, 0], [beat('land').start + 1, 0.85, 'inOutSine'],
    [cues.launch, 0.85], [cues.clouds, 0.15, 'inOutSine'],
    [beat('moonlanding').start, 0.5, 'inOutSine'], [cues.reflection, 0.5],
    [cues.now, 0, 'inOutSine'], [cues.lookBack, 0], [cues.finalTitle, 0.85, 'inOutSine'],
  ]);
  const gain: Vec3 = [0.94 + 0.10 * warmth, 0.995, 1.055 - 0.12 * warmth];
  const sat = keys(t, [[0, 1.0], [beat('laststars').start - 2, 1.0], [beat('epilogue').start, 0.55], [beat('epilogue').start + 9, 0.9]]);
  return { gain, lift: [0.00044, 0.00084, 0.00135], gamma: [0.99, 1.015, 1.035], saturation: sat, contrast: 1.035 };
}

export default defineProject({
  id: 'arrow-of-time',
  title: 'The Arrow of Time',
  width: 1920,
  height: 1080,
  fps: T.fps,
  duration: T.duration,
  audio: '/out/audio/score.wav',
  fonts: ['500 51px Cinzel', '400 25px Jost', 'italic 500 45px "Cormorant Garamond"', 'italic 400 51px "Cormorant Garamond"'],
  motionBlur: 1,
  shutter: 0.5,
  shots,
  text: buildText(),
  markers: Object.entries(T.cues).map(([label, t]) => ({ t, label })),
  look: (t) => ({
    ...grade(t),
    letterbox: 1,
    ...scrimAt(t),
    flash: flashAt(t),
    exposure: exposureAt(t),
    shake: shakeAt(t),
    bloom: 0.075,
    bloomRadius: 1.0,
    // Reserve flares for compact stellar sources. Broad skies have their own scatter.
    streak: t < cues.bang || t >= beat('land').start ? 0 : 0.009,
    streakThreshold: 5.0,
    vignette: 0.36,
    grain: 0.017,
    grainSize: 1.5,
    halation: 0.10,
    aberration: 0.09,
    tonemap: 'aces',
    ...civilizationLook(t),
    ...sunriseLook(t),
    ...mammalsLook(t),
    // Each act's shot file may override the look for its own beats.
    ...universeLook(t),
    ...dawnLook(t),
    ...sunLook(t),
    ...futureLook(t),
    ...endLook(t),
  }),
});
