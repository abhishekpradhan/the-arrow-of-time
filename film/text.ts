// Typography for The Arrow of Time: every caption is generated from timeline.json.
import { drawText, ease, fontString, layoutGlyphs, lifeOf, type TextItem, type TextStyle } from '@engine';
import T from './timeline.json';

export const STYLE = {
  era: {
    family: 'Jost',
    weight: 400,
    size: 25,
    tracking: 0.28,
    uppercase: true,
    color: '#f1d8af',
    shadow: { color: 'rgba(0,0,0,0.72)', blur: 14 },
  },
  title: {
    family: 'Cinzel',
    weight: 500,
    size: 51,
    tracking: 0.13,
    uppercase: true,
    color: '#ffffff',
    shadow: { color: 'rgba(0,0,0,0.49)', blur: 24 },
    glow: { color: 'rgba(255,214,170,0.2)', blur: 26, strength: 0.8 },
  },
  line: {
    family: 'Cormorant Garamond',
    weight: 500,
    italic: true,
    size: 45,
    tracking: 0.012,
    color: '#f3ece1',
    shadow: { color: 'rgba(0,0,0,0.81)', blur: 16 },
  },
  whisper: {
    family: 'Cormorant Garamond',
    weight: 400,
    italic: true,
    size: 51,
    tracking: 0.018,
    color: '#efe7da',
    glow: { color: 'rgba(255,230,200,0.06)', blur: 18 },
  },
  small: {
    family: 'Jost',
    weight: 400,
    size: 26,
    tracking: 0.05,
    color: '#cfc6b8',
    shadow: { color: 'rgba(0,0,0,0.6)', blur: 10 },
  },
  main: {
    family: 'Cinzel',
    weight: 500,
    size: 118,
    tracking: 0.14,
    uppercase: true,
    color: '#ffffff',
    shadow: { color: 'rgba(40,10,0,0.3)', blur: 40 },
    glow: { color: 'rgba(255,200,140,0.17)', blur: 36 },
  },
} satisfies Record<string, TextStyle>;

/** Where a chapter card sits: a preset name, or a preset with its anchor moved. */
export type LayoutSpec = Anchor | { at?: Anchor; x?: number; y?: number };
export type Anchor = 'lower' | 'lower-left' | 'lower-right' | 'left' | 'right' | 'upper-left' | 'upper-right' | 'upper' | 'center';

export type Beat = {
  start: number;
  end: number;
  card: string;
  era?: string;
  title?: string;
  line?: string;
  layout?: LayoutSpec;
  /** Seconds to hold the card back (let an event play before the text arrives). */
  captionDelay?: number;
  /** When the card leaves, if before its beat ends (film seconds). */
  captionUntil?: number;
  /** A line with line breaks arrives a line at a time, this many seconds apart (a quotation read
   * at the pace it was spoken). */
  lineStagger?: number;
  /** Montage dates and their short lines arrive together with the chord. */
  onBeat?: boolean;
  /** Fast cards; each may override the beat's `layout` to sit clear of its scene. */
  montage?: { t: number; until?: number; year?: number; era: string; title: string; line?: string; layout?: LayoutSpec }[];
};

export interface Place {
  /** Anchor in caption space: x 0..1 across the frame, y 0..1 down the visible picture. */
  x: number;
  y: number;
  align: 'left' | 'center' | 'right';
  /** Which part of the text block sits on the anchor. */
  v: 'top' | 'middle' | 'bottom';
}

/** Side margins sit on a 1/12 grid, just inside title-safe. */
const PLACES: Record<Anchor, Place> = {
  lower: { x: 0.5, y: 0.86, align: 'center', v: 'bottom' },
  'lower-left': { x: 0.083, y: 0.84, align: 'left', v: 'bottom' },
  'lower-right': { x: 0.917, y: 0.84, align: 'right', v: 'bottom' },
  left: { x: 0.083, y: 0.5, align: 'left', v: 'middle' },
  right: { x: 0.917, y: 0.5, align: 'right', v: 'middle' },
  'upper-left': { x: 0.083, y: 0.16, align: 'left', v: 'top' },
  'upper-right': { x: 0.917, y: 0.16, align: 'right', v: 'top' },
  upper: { x: 0.5, y: 0.16, align: 'center', v: 'top' },
  center: { x: 0.5, y: 0.5, align: 'center', v: 'middle' },
};

export function placeOf(spec: LayoutSpec | undefined): Place {
  if (!spec) return PLACES.lower;
  if (typeof spec === 'string') return PLACES[spec];
  const base = PLACES[spec.at ?? 'lower'];
  return { ...base, x: spec.x ?? base.x, y: spec.y ?? base.y };
}

/** Scrim ellipse (caption space) that sits behind a card placed at `p`. */
export function scrimFor(p: Place): { center: [number, number]; radius: [number, number] } {
  if (p.align === 'center' && p.v === 'bottom') return { center: [0.5, 1.0], radius: [1.1, 0.42] };
  const cx = p.align === 'left' ? p.x + 0.15 : p.align === 'right' ? p.x - 0.15 : p.x;
  const cy = p.v === 'top' ? p.y + 0.1 : p.v === 'bottom' ? p.y - 0.1 : p.y;
  return { center: [cx, cy], radius: p.align === 'center' ? [0.5, 0.34] : [0.36, 0.42] };
}

/** The card and its pool of shade enter and leave together, even on a short cut. */
export function cardTiming(b: Beat) {
  const start = b.start + 0.5 + (b.captionDelay ?? 0);
  const end = b.captionUntil ?? b.end - 0.25;
  const fade = b.onBeat ? Math.min(0.25, (end - start) * 0.13) : Math.min(0.82, (end - start) * 0.22);
  return { start, end, fade };
}

/** Settle the words quickly, then hold them still while the camera moves. */
function chapter(b: Beat): TextItem {
  const { start, end, fade } = cardTiming(b);
  const place = placeOf(b.layout);
  const lines: { text: string; style: TextStyle; delay: number; gap: number; mode: 'blur' | 'fade' }[] = [];
  if (b.era) lines.push({ text: b.era, style: STYLE.era, delay: 0, gap: 0, mode: 'fade' });
  if (b.title) lines.push({ text: b.title, style: STYLE.title, delay: b.era ? 0.25 : 0, gap: b.era ? 62 : 0, mode: 'blur' });
  b.line?.split('\n').forEach((text, i) => {
    const gap = i > 0 ? 46 : b.title ? 58 : b.era ? 54 : 0;
    lines.push({ text, style: STYLE.line, delay: b.onBeat ? 0 : (b.title ? 0.75 : b.era ? 0.36 : 0) + i * (b.lineStagger ?? 1.2), gap, mode: 'blur' });
  });
  // Baselines relative to the first line, and the block's ink extent (design px).
  const baselines: number[] = [];
  lines.reduce((y, l) => (baselines.push(y + l.gap), y + l.gap), 0);
  const top = baselines[0] - lines[0].style.size * 0.74;
  const bottom = baselines[baselines.length - 1] + lines[lines.length - 1].style.size * 0.24;
  const anchorOffset = place.v === 'top' ? top : place.v === 'bottom' ? baselines[baselines.length - 1] : (top + bottom) / 2;
  return {
    start,
    end,
    draw(ctx, t, L) {
      const x = place.x * L.w;
      const y0 = L.top + place.y * (L.bottom - L.top) - anchorOffset * L.s;
      lines.forEach((l, i) => {
        const s0 = start + l.delay;
        if (t < s0) return;
        const y = y0 + baselines[i] * L.s;
        const life = lifeOf(t, s0, end, fade, fade);
        // Hanging punctuation: a quotation's opening mark sits out in the margin, so the words of
        // every line (and the era above) share one left edge.
        let hang = 0;
        if (place.align === 'left' && /^[\u201c\u2018]/.test(l.text)) {
          ctx.font = fontString(l.style, L.s);
          hang = ctx.measureText(l.text[0]).width + (l.style.tracking ?? 0) * l.style.size * L.s;
        }
        drawText(ctx, l.text, x - hang, y, l.style, L.s, place.align, {
          inP: life.inP,
          outP: life.outP,
          lifeP: life.lifeP,
          mode: l.mode,
          blur: b.onBeat ? 2 : 6,
        });
      });
    },
  };
}

/** Keep the words and the shade on one envelope. Leave two frames clear before the cut. */
export function montageCard(b: Beat, i: number): Beat | undefined {
  const m = b.montage?.[i];
  if (!m?.line) return;
  const end = b.montage?.[i + 1]?.t ?? b.end;
  return {
    card: 'chapter', onBeat: true, line: m.line, era: m.era, layout: m.layout ?? b.layout,
    start: m.t, end, captionDelay: -0.5, captionUntil: m.until ?? end - 2 / T.fps,
  };
}

function montage(b: Beat): TextItem[] {
  return (b.montage ?? []).flatMap((_, i) => {
    const card = montageCard(b, i);
    return card ? [chapter(card)] : [];
  });
}

function whisper(start: number, end: number, text: string, y = 0.52): TextItem {
  return {
    start,
    end,
    draw(ctx, t, L) {
      const life = lifeOf(t, start, end, 1.4, 1.2);
      drawText(ctx, text, L.w / 2, L.top + y * (L.bottom - L.top), STYLE.whisper, L.s, 'center', {
        inP: life.inP,
        outP: life.outP,
        lifeP: life.lifeP,
        mode: 'blur',
        blur: 16,
        trackingDrift: 0.012,
      });
    },
  };
}

function mainTitle(start: number, end: number, text: string): TextItem {
  return {
    start,
    end,
    draw(ctx, t, L) {
      // Small connecting words centred on the cap height, with an optical
      // space on either side. Let the whole title resolve as one image.
      const life = lifeOf(t, start, end, Math.min(2.25, (end - start) * 0.31), 1.15);
      const tracking = STYLE.main.tracking + 0.036 * ease.inOutSine(life.lifeP);
      const gap = (44 + 14 * life.lifeP) * L.s;
      const words = text.split(' ').map((word) => {
        const size = /^(the|of)$/i.test(word) ? 56 : STYLE.main.size;
        const style = { ...STYLE.main, size, tracking };
        const { width } = layoutGlyphs(ctx, word, style, L.s, tracking * size * L.s);
        return { word, style, width };
      });
      const width = words.reduce((w, word) => w + word.width + gap, -gap);
      let x = (L.w - width) / 2;
      for (const { word, style, width } of words) {
        const y = (L.top + L.bottom) / 2 + 0.36 * style.size * L.s;
        drawText(ctx, word, x, y, style, L.s, 'left', {
          inP: life.inP, outP: life.outP, mode: 'blur', blur: 19,
        });
        x += width + gap;
      }
    },
  };
}

/** Closing credit set beneath the title. */
function credit(start: number, end: number, text: string): TextItem {
  return {
    start,
    end,
    draw(ctx, t, L) {
      const life = lifeOf(t, start, end, 0.75, 1.0);
      drawText(ctx, text, L.w / 2, L.top + 0.684 * (L.bottom - L.top), STYLE.era, L.s, 'center', {
        inP: life.inP,
        outP: life.outP,
        lifeP: life.lifeP,
        mode: 'blur',
        blur: 8,
        trackingDrift: 0.012,
      });
    },
  };
}

/** The closing credits, over black after the final title: what the film was made with, and whose
 * work it borrows (THIRD_PARTY_NOTICES.md has the details). The sources arrive a beat after the
 * headline and all leave together. */
function credits(c: { start: number; end: number; head: string; line: string; names: string[] }): TextItem {
  return {
    start: c.start,
    end: c.end,
    draw(ctx, t, L) {
      const y = (v: number) => L.top + v * (L.bottom - L.top);
      const blocks: { text: string; style: TextStyle; at: number; delay: number }[] = [
        { text: c.head, style: STYLE.era, at: 0.3, delay: 0 },
        { text: c.line, style: STYLE.line, at: 0.39, delay: 0.5 },
        ...c.names.map((text, i) => ({ text, style: STYLE.small, at: 0.56 + 0.068 * i, delay: 1.6 + 0.15 * i })),
      ];
      for (const b of blocks) {
        if (t < c.start + b.delay) continue;
        const life = lifeOf(t, c.start + b.delay, c.end, 1.2, 1.2);
        drawText(ctx, b.text, L.w / 2, y(b.at), b.style, L.s, 'center', {
          inP: life.inP,
          outP: life.outP,
          lifeP: life.lifeP,
          mode: 'blur',
          blur: 8,
          trackingDrift: 0.02,
        });
      }
    },
  };
}

export function buildText(): TextItem[] {
  const items: TextItem[] = [];
  for (const b of T.beats as Beat[]) {
    if (b.card === 'chapter') items.push(chapter(b));
    else if (b.card === 'montage') items.push(...montage(b));
    else if (b.card === 'whisper' && b.line) items.push(whisper(b.start + (b.captionDelay ?? 0.6), b.captionUntil ?? b.end - 0.2, b.line, b.layout ? placeOf(b.layout).y : undefined));
  }
  const whispers: { start: number; end: number; text: string; y?: number }[] = [...T.prologueLines, ...T.epilogueLines];
  for (const l of whispers) items.push(whisper(l.start, l.end, l.text, l.y));
  for (const c of T.titleCards as { start: number; end: number; text: string; credit?: string }[]) {
    items.push(mainTitle(c.start, c.end, c.text));
    if (c.credit) items.push(credit(c.start + 1.55, c.end, c.credit));
  }
  items.push(credits(T.credits));
  return items;
}
