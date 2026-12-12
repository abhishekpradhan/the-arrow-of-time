// On the second piano chord we cut into the observer's eye. In the coda,
// the same eye comes out of the dark with Earth in the catchlight.
import { prog, type Shot } from '@engine';
import { beat, cues } from '../lib';

export const glint = [0.19, 0.172] as const;
export const returnDissolve = 2.4;

export function gaze(reprise: boolean): Shot {
  const start = reprise ? cues.lookBack : cues.lookUp;
  const end = reprise ? cues.picardy : beat('caves').start;
  return {
    id: reprise ? 'lookBack' : 'lookUp',
    start,
    end,
    fadeOut: reprise ? returnDissolve : 0,
    render(c) {
      c.fullscreen(c.e.program('#include <arrow-of-time/gaze>', 'gaze'), {
        uReturn: reprise ? 1 : 0,
        uDotPos: [...glint],
        uLight: reprise ? prog(c.time, start, start + 3.8, 'inOutSine') : 1,
      });
    },
  };
}
