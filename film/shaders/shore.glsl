// Down at the waterline. A swell runs over the sill and recedes, leaving
// the animal briefly silhouetted against the bright reflected sky.
#include <illustration>
#include <creatures>
in vec2 vUv;
out vec4 fragColor;
uniform vec2 uRes;
uniform float uAspect, uT, uProg;

const vec3 ink = vec3(0.006, 0.012, 0.019);
const vec3 rim = vec3(1, 0.59, 0.26);
const float horizon = 0.035;
float bank(float x) {
  return -0.17 + 0.115 * x + 0.086 * smoothstep(0.26, 0.93, x)
    + 0.004 * gnoise(vec2(36.0 * x, 4)) + 0.0018 * gnoise(vec2(133.0 * x, 39));
}

void main() {
  vec2 p = centered(vUv, uAspect);
  float px = 1.0 / uRes.y;
  float t = uT;
  float pan = 0.12 * (uProg - 0.5);
  vec2 sun = vec2(-0.095 - 0.13 * pan, 0.087 + 0.016 * uProg);
  vec2 a = p;
  a.y = horizon + abs(p.y - horizon);
  float depth = max(0.0, horizon - p.y);
  float surge = 0.0;
  if (depth > 0.0) {
    // Perspective compresses the wind ripples towards the horizon.
    vec2 w = vec2((p.x + pan * 0.24) * 2.4, 19.0) / (depth + 0.046);
    surge = gfbm(w + vec2(t * 0.6, -t * 2.3), 4);
    a.y += 0.078 * surge * smoothstep(0.0, 0.08, depth);
    a.x += depth * surge * 1.6;
  }
  vec3 air = airAt(a.x, horizon, sun, 3.0);
  vec3 col = paintSky(a, horizon, sun, 3.0);
  vec4 cloud = stratus(a, sun, 3.0, horizon, 0.18, 0.145, 0.88, t, 2.0);
  col = mix(col, col * vec3(0.46, 0.63, 0.91), smoothstep(0.1, 0.34, a.y));
  col = col * (1.0 - cloud.a) + cloud.rgb;
  col += sunDisc(a, sun, 0.045, 3.0) * (1.0 - 0.72 * cloud.a);
  if (depth > 0.0) {
    col *= mix(vec3(0.69, 0.81, 0.96), vec3(0.11, 0.31, 0.48), smoothstep(0.0, 0.38, depth));
    col += rim * 3.6 * exp(-abs(p.x - sun.x) * 8.0) * smoothstep(0.12, 0.38, surge);
  }
  // The mouths of two headlands, cut into the sun and its reflection.
  for (int i = 0; i < 2; i++) {
    float side = i == 0 ? -1.0 : 1.0;
    float x = (p.x + pan * 0.18) * side;
    float headland = smoothstep(0.22 - side * 0.1, 0.86, x) * (0.09 + 0.13 * gfbm(vec2(x * 5.0, side), 6));
    float edge = max(a.y - horizon - headland, 0.22 - side * 0.1 - x);
    fill(col, edge, 0.002 + px, inkIn(air, depth > 0.0 ? 0.31 : 0.42, ink));
  }
  col += air * 0.24 * mistBand(p, horizon, 0.019, t, 7.0);

  // One long heave, then a shorter one. Forefins brace as the tail
  // clears the channel. The camera travels with the head.
  vec2 q = p + vec2(pan, 0);
  float stride = 0.15 * smoothstep(0.8, 2.35, t) + 0.12 * smoothstep(3.45, 4.95, t);
  float x = -0.16 + stride;
  float s = 0.46;
  vec2 animal = rot2(-0.115) * (q - vec2(x, -0.179 + 0.115 * x)) / s;
  float phase = 2.4 * (t - 0.21);
  float d = sdTiktaalik(animal, phase) * s;
  vec2 gradient = vec2(dFdx(d), dFdy(d));
  float gleam = rimLight(d, gradient, normalize(sun - p + 0.0001), 0.0036);
  vec3 scales = ink * (1.0 + 0.5 * gfbm(animal * 120.0, 4));
  scales += rim * gleam * (0.49 + 0.38 * gnoise(animal * 177.0));
  vec2 head = animal - vec2(0, tikLift(phase));
  float eye = length(head - vec2(0.443, 0.227));
  float mouth = abs(head.y - 0.138 + 0.036*(head.x-0.46));
  scales += rim * 0.044 * exp(-mouth*260.0) * smoothstep(0.394,0.512,head.x);
  float fin = tikFin(animal,phase,0.0);
  scales += rim * 0.13 * exp(-abs(fin)*132.0) * (1.0-smoothstep(0.1,0.22,animal.y));
  scales += vec3(0.012,0.019,0.024) * smoothstep(0.0,0.1,-d/s);
  scales += vec3(0.85, 0.47, 0.2) * exp(-eye * 185.0);
  fill(col, d, px, scales);

  // Foamy edge coming up the wet ledge and draining back through pools.
  float lip = bank(q.x);
  float h = p.y - lip;
  vec3 ground = ink * (1.0 + 0.31 * gfbm(q * 43.0, 4));
  float pools = gfbm(q * vec2(9.0, 96.0) + surge * 0.1, 4);
  ground += air * (0.16 + 0.2 * surge) * smoothstep(0.19, 0.38, pools) * (1.0 - smoothstep(0.0, 0.6, q.x));
  ground += rim * 0.12 * exp(-abs(h) * 160.0) * smoothstep(-0.06, 0.05, d);
  fill(col, h, px, ground);
  float level = -0.113 - 0.037 * smoothstep(0.1, 2.7, t) + 0.013 * sin(t * 2.5 + 0.32);
  float wave = p.y - level + 0.011 * gfbm(vec2(q.x * 11.0 - t, t * 1.2), 4);
  float water = (1.0 - smoothstep(-0.004, 0.004, wave)) * (1.0 - smoothstep(0.075, 0.27, q.x));
  vec3 surf = mix(ink, vec3(0.29, 0.21, 0.17), saturate(0.39 + surge * 0.9 + pools * 0.7));
  surf += rim * (0.18 + 0.5 * abs(surge)) * exp(-abs(wave) / 0.006);
  // The rear stays submerged. Carry dim, refracted scales and a
  // widening bow ripple through the surface instead of cutting off the tail.
  float body = 1.0-smoothstep(-0.005,0.003,d + surge*0.021);
  surf = mix(surf,scales,0.67*body*exp(-abs(wave)*15.0));
  surf += rim * 0.23 * exp(-abs(wave)*164.0) * exp(-abs(d)*10.0);
  col = mix(col, surf, water);

  // Plants bracket the lens at two different depths.
  for (int i = 0; i < 8; i++) {
    float fi = float(i);
    float bx = 0.57 + 0.083 * fi;
    float scale = 0.118 + 0.17 * hash11(fi + 3.3);
    float plant = sdFern((q - vec2(bx, bank(bx) - 0.014)) / scale, t, fi, 1.0) * scale;
    fill(col, plant, px, ink);
  }
  vec2 fg = p + vec2(2.4 * pan, 0);
  fill(col, sdFern((fg + vec2(0.87, 0.47)) / 0.44, t, 1.0, 1.0) * 0.44, 0.011, ink * 0.5);
  col += rim * 0.048 * mistBand(p, -0.18, 0.076, t, 1.0);
  fragColor = vec4(col, 1);
}
