// A long lens through a gap in the undergrowth. The herd wades across
// the far bank. The camera tracks the nearer animal until the sky lights up.
#include <illustration>
#include <creatures>
in vec2 vUv;
out vec4 fragColor;
uniform vec2 uRes;
uniform float uAspect, uT, uStreak, uPan;
const vec3 ink = vec3(0.008, 0.007, 0.013);
const float hy = -0.085;
float track(float x) {
  return -0.295 + 0.017 * gfbm(vec2(x * 4.0, 1.3), 4) + 0.003 * gnoise(vec2(x * 94.0, 9.0));
}
void main() {
  vec2 p = centered(vUv, uAspect);
  float px = 1.0 / uRes.y;
  float t = uT;
  vec2 sun = vec2(0.19 - 0.035 * uPan, 0.06 - 0.004 * t);
  vec3 haze = airAt(p.x, hy, sun, 1.0);
  vec3 col = paintSky(p, hy, sun, 1.0) * mix(vec3(1.0, 0.77, 0.57), vec3(0.68, 0.55, 0.87), smoothstep(hy, 0.3, p.y));
  col += sunDisc(p, sun, 0.123, 1.3) * 0.68;
  vec4 veil = stratus(p, sun, 1.0, hy, 0.15, 0.155, 0.96, t, 4.2);
  col = col * (1.0 - 0.85 * veil.a) + veil.rgb * 0.69;
  // A point of light first, before the atmospheric entry seen from orbit.
  vec2 stone = vec2(0.67-0.21*uStreak,0.283-0.082*uStreak);
  float r = length(p-stone);
  col += vec3(1,0.83,0.58)*uStreak*uStreak*(3.6*exp(-r/0.0027)+0.32*exp(-r/0.028));

  vec2 farP = p + vec2(0.12 * uPan, 0);
  float x = farP.x;
  float ridge = -0.048 + 0.12 * gfbm(vec2(x * 3.1, 13.0), 6);
  float cone = -0.07 + 0.216 * exp(-abs(x - 0.648) * 5.6);
  cone = min(cone, 0.105 - 0.018 * exp(-abs(x - 0.648) * 66.0));
  float h;
  float smoke = smokeColumn(farP, vec2(0.648, 0.091), -0.69, 0.29, 0.063, t * 0.28, 4.0, h);
  col = mix(col, vec3(0.22, 0.092, 0.104), smoke * 0.8 * (1.0 - h));
  float mountains = max(ridge, cone + 0.017 * gfbm(vec2(x * 22.0, 2.1), 4));
  fill(col, p.y - mountains, px, inkIn(haze, 0.34, ink));
  // A broken treeline seen through mist.
  float forest = -0.078 + 0.038 * gfbm(vec2(x * 7.0, 8.0), 4) + 0.012 * gnoise(vec2(x * 172.0, 8.0));
  fill(col, p.y - forest, px, inkIn(haze, 0.165, ink));
  col += haze * 0.12 * mistBand(p, hy, 0.042, t, 6.0);
  vec2 mid = p + vec2(uPan * 0.34, 0);
  // Wind stipples reflections on the far shallows.
  float chop = gfbm(mid * vec2(24.0, 380.0) + vec2(0, t), 3);
  float shore = -0.119 + 0.003 * chop;
  float lake = 0.16 + 0.20 * exp(-abs(p.x - sun.x) * 5.0) + 0.14 * chop;
  fill(col, p.y - shore, px, haze * lake);
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    float s = 0.134 - fi * 0.016;
    vec2 base = vec2(-0.6 + fi * 0.295 + t * 0.013, -0.141 + 0.006 * fi);
    vec2 q = (mid - base) / s;
    float d = sdSauropod(q, t * 0.75, fi * 1.7) * s;
    fill(col, d, px, inkIn(haze, 0.045 + 0.019 * fi, ink));
    if (q.y < 0.0) {
      q.y = -q.y;
      q.x += 0.18 * chop;
      float reflected = sdSauropod(q, t * 0.75, fi * 1.7) * s;
      col = mix(col, haze * 0.072, cover(reflected, 0.004) * 0.67);
    }
  }
  col += haze * 0.19 * mistBand(mid, shore - 0.009, 0.038, t, 3.5);
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    vec2 c = vec2(-1.36 + t * (0.205 + fi * 0.012) + fi * 0.216, 0.322 - 0.009 * fi + 0.013 * sin(t * 0.75 + fi));
    float s = 0.059 - fi * 0.008;
    fill(col, sdPtero((mid - c) / s, t, fi * 2.0) * s, px, inkIn(haze, 0.034 + 0.023 * fi, ink));
  }
  // The path and the animal share a ground height. Warm edge against
  // the sun, bounced sky on the underside, kicked-up dust at the feet.
  vec2 nearP = p + vec2(uPan, 0);
  float y = track(nearP.x);
  fill(col, p.y - y, px, ink);
  const float speed = 0.103;
  float hip = -0.66 + speed * t;
  float scale = 0.446;
  vec2 q = (nearP - vec2(hip, track(hip))) / scale;
  float w = t*speed*TAU/(0.65*scale);
  float d = sdTrex(q, w/2.4, 0.0)*scale;
  float hide = gfbm(q*161.0,3);
  d += hide*0.0021*smoothstep(0.26,0.62,q.y);
  vec2 g = vec2(dFdx(d), dFdy(d));
  float back = exp(-length(p - sun) * 3.8);
  float edge = rimLight(d, g, normalize(sun - p + 0.0001), 0.003);
  vec3 nearCol = ink + vec3(0.072, 0.03, 0.009) * back;
  nearCol += vec3(1, 0.46, 0.13) * edge * back * (0.6 + 0.75 * fbm(q * 149.0, 3));
  vec2 face = trexHead(q,w);
  float brow = sdTaper(face,vec2(0.046,0.091),vec2(0.089,0.087),0.012,0.004);
  vec2 eye = face-vec2(0.065,0.067);
  float glint = exp(-length(eye)*292.0);
  float browLight = exp(-abs(brow)*125.0) + 0.85 * exp(-abs(face.y-0.07+0.049*face.x)*175.0)*band(face.x,0.17,0.274,0.036);
  float muscle = sdBezierTaper(q,vec2(0.22,0.542),vec2(0.25,0.62),vec2(0.37,0.685),0.037,0.014);
  nearCol += vec3(1,0.54,0.19)*(0.46*glint + (0.03*browLight+0.009*exp(-abs(muscle)*71.0))*(0.74+hide));
  fill(col, d, px, nearCol);
  col += vec3(1, 0.39, 0.12) * (0.22 * mistBand(nearP, y + 0.02, 0.043, t * 1.5, 4.5) * exp(-abs(q.x + 0.17) * 3.8) + back * back * 0.053);
  // Cycads close to the lens move fastest.
  vec2 fg = p + vec2(1.85 * uPan, 0);
  for (int i = 0; i < 5; i++) {
    float fi = float(i);
    float bx = i == 0 ? -1.025 : i == 1 ? -0.82 : i == 2 ? 0.875 : i == 3 ? 1.08 : 0.53;
    float s = i == 0 ? 0.425 : i == 2 ? 0.38 : 0.17 + 0.085 * hash11(fi);
    vec2 plant = (fg - vec2(bx, -0.468)) / s;
    float leaf = i == 0 || i == 2 ? sdCycad(plant, t, fi, 1.0) : sdFern(plant, t, fi, 1.0);
    fill(col, leaf * s, 0.006 + px, ink * 0.37);
  }
  fragColor = vec4(col, 1.0);
}
