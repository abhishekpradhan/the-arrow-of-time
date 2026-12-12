#include <noise>
#include <color>
#include <creatures>
in vec2 vUv; out vec4 fragColor;
uniform vec2 uRes; uniform float uAspect, uT;
vec3 water(float y) {
  vec3 top = vec3(0.18, 0.5, 0.55), mid = vec3(0.025, 0.16, 0.22), deep = vec3(0.005, 0.04, 0.07);
  return y > 0.0 ? mix(mid, top, smoothstep(0.0, 0.55, y)) : mix(deep, mid, smoothstep(-0.5, 0.0, y));
}
// Silhouette over the background, faded into the water by distance (fog).
void layer(inout vec3 col, float d, float px, float fog, float y) {
  float a = 1.0 - smoothstep(-px, px, d);
  vec3 sil = mix(vec3(0.004, 0.02, 0.03), water(y) * 0.9, fog);
  col = mix(col, sil, a);
}
void main() {
  float t = uT;
  float px = 1.0 / uRes.y;
  float pan = (t - 4.0) * 0.028;
  vec2 p = centered(vUv, uAspect);
  vec3 col = water(p.y) * vec3(0.42, 0.58, 0.72);
  // Perspective ripples and a fan of shafts from the overhead sun.
  vec2 lamp = vec2(0.32 + 0.23 * pan, 0.50);
  float angle = (p.x - lamp.x) / max(0.56 - p.y, 0.03);
  float sun = exp(-1.5 * abs(angle));
  float shaft = fbm(vec2(angle * 8.5, t * 0.32), 4);
  float threads = vnoise(vec2(angle * 56.0 + 0.6 * shaft, -0.31 * t));
  float beams = (0.11 + 1.5 * shaft * shaft + 0.38 * threads) * (0.055 + sun);
  vec3 blue = vec3(0.33, 0.88, 0.87);
  col += blue * beams * (0.085 + 0.91 * smoothstep(-0.38, 0.48, p.y));
  float dist = length((p - lamp) * vec2(0.63, 1.0));
  col += vec3(0.74, 1, 0.81) * 2.6 * exp(-dist * 7.4);
  float depth = max(0.56 - p.y, 0.06);
  vec2 w = vec2((p.x - pan * 0.16) * 1.6, 0.83) / depth;
  float ripples = gfbm(w + vec2(t * 0.28, t * 0.16), 5);
  col *= 1.0 + 1.52 * ripples * smoothstep(0.19, 0.39, p.y);
  // Another shoal, nearly lost in the haze.
  for (int i = 0; i < 7; i++) {
    vec3 seed = hash31(float(i) + 5.7);
    vec2 c = vec2(0.38 + 0.85 * seed.x - 0.124 * t, 0.085 + 0.17 * seed.y + 0.014 * sin(2.1 * t + seed.z * TAU));
    float s = 0.039 + 0.048 * seed.z;
    vec2 fish = (p - c) * vec2(-1.0, 1.0) / s;
    float d = sdAnomalocaris(fish, t + seed.z * TAU) * s;
    col *= 1.0 - (0.12 + 0.25 * seed.z) * fillAA(d, 0.003 + px);
  }
  p.x -= pan * 0.65;
  // Seafloor with caustics.
  float fy = -0.276 + 0.025 * sin(p.x * 2.7 + 1.0) + 0.012 * gnoise(vec2(p.x * 9.0, 0.0));
  if (p.y < fy) {
    vec2 cw = worley(vec2(p.x * 14.0, (p.y - fy) * 40.0) + vec2(t * 0.3, t * 0.2));
    vec2 cw2 = worley(vec2(p.x * 9.0 + 3.0, (p.y - fy) * 25.0) - vec2(t * 0.2, t * 0.25));
    float caus = pow(max(1.0 - (cw.y - cw.x), 0.0), 6.0) * 0.6 + pow(max(1.0 - (cw2.y - cw2.x), 0.0), 8.0) * 0.5;
    vec3 sand = mix(vec3(0.09, 0.14, 0.12), vec3(0.2, 0.28, 0.22), smoothstep(fy - 0.2, fy, p.y));
    col = sand * (0.6 + 0.9 * caus);
    col = mix(col, water(fy), 0.35);
  }
  // Branching and tubular sponges among clumps of algae.
  for (int i = 0; i < 6; i++) {
    float fi = float(i);
    float x = -0.95 + fi * 0.38 + 0.07 * sin(fi * 5.3);
    float s = 0.116 + 0.12 * fract(fi * 0.71);
    vec2 q = (p - vec2(x, fy - 0.013)) / s;
    q.x += 0.087 * sin(4.0*q.y+fi) * q.y;
    float d = sdTaper(q,vec2(0),vec2(0.08,0.83),0.083,0.152);
    if (i==1 || i==4) d = sdSponge(q*vec2(0.92,1.52));
    d += 0.016 * gnoise(q*19.0);
    layer(col, d * s, px, 0.6, p.y);
  }
  // Trilobites crawling along the bottom.
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    float s = 0.07 + 0.02 * fract(fi * 0.37);
    float dir = mod(fi, 2.0) < 1.0 ? 1.0 : -1.0;
    float x = -0.6 + fi * 0.45 + dir * uT * 0.015;
    vec2 q = (p - vec2(x, fy - 0.004)) / s;
    q.x *= dir;
    layer(col, sdTrilobite(q, t + fi) * s, px, 0.25, p.y);
  }
  // Glowing jellyfish drifting up.
  for (int i = 0; i < 3; i++) {
    float fi = float(i);
    vec2 c = vec2(-0.55 + fi * 0.62, -0.10 + 0.044 * fi + uT * 0.034 + 0.016 * sin(2.2 * t + fi * 2.0));
    float s = 0.177 - 0.013 * fi;
    vec2 q = (p - c) / s;
    float d = sdJelly(q, t, fi * 2.0) * s;
    float glow = exp(-max(d, 0.0) / 0.006) * 0.35 + (1.0 - smoothstep(-px, px, d)) * 0.25;
    col += vec3(0.35, 0.8, 1.0) * glow * (0.5 + 0.5 * sin(t * 2.2 + fi * 2.0 + 1.0)) * 0.8;
  }
  // Anomalocaris sweeping through the foreground, right to left.
  {
    float s = 0.31 + 0.34 * smoothstep(1.0, 6.8, t);
    vec2 c = vec2(1.29 - t * 0.302, 0.049 + 0.036 * sin(t * 0.83));
    vec2 q = rot2(0.105 * cos(t * 0.83)) * ((p - c) / s);
    q.x = -q.x;
    q.y += 0.026 * sin(6.4 * q.x + t * 3.4);
    float d = sdAnomalocaris(q, t) * s;
    vec2 gradient = vec2(dFdx(d), dFdy(d));
    float rim = max(0.0, dot(gradient / max(length(gradient), 1e-5), normalize(lamp - p + 1e-5)));
    float plates = 0.5 + 0.5 * cos(q.x * 62.83 - q.y * 22.0);
    vec3 shell = mix(vec3(0.009, 0.026, 0.044), vec3(0.066, 0.148, 0.157), smoothstep(-0.12, 0.20, q.y) * (0.4 + 0.55 * plates));
    float ridge = exp(-100.0 * abs(q.y - 0.049));
    float flecks = gfbm(q * 94.0,3);
    shell *= 1.0 + 0.66 * flecks;
    shell += vec3(0.46,0.21,0.055) * (0.19+0.63*ridge)*plates*smoothstep(-0.16,0.062,q.y);
    shell += vec3(0.45, 0.89, 0.75) * exp(-abs(d) * 341.0) * rim;
    shell += vec3(0.86, 1.0, 0.85) * exp(-length(q - vec2(0.677, 0.201)) * 162.0);
    col = mix(col, shell, fillAA(d, px));
    col += blue * beams * 0.032;
  }
  // A soft foreground and bright suspended grains slide by the lens.
  p.x -= pan * 2.2;
  for (int i = 0; i < 5; i++) {
    float fi = float(i);
    float s = 0.27 + 0.19 * hash11(4.7 + fi);
    vec2 q = (p - vec2(-1.28 + 0.63 * fi, -0.594)) / s;
    float fronds = 1.0;
    for (int j=0; j<7; j++) {
      float f = float(j)-3.0;
      vec2 top = vec2(f*0.074+0.075*sin(0.85*t+fi),0.31+0.59*hash11(7.0*fi+f));
      fronds = min(fronds,sdBezierTaper(q,vec2(0),vec2(f*0.015,0.4),top,0.043,0.007));
    }
    layer(col, fronds * s, px + 0.008, 0.0, p.y);
  }
  for (int i = 0; i < 3; i++) {
    float fi = float(i);
    float density = 12.0 + 26.0 * fi;
    vec2 g = p * density + vec2(t * 0.4 + 0.25 * sin(p.y * 6.0 + t), t * 0.83);
    vec3 hh = hash32(floor(g) + fi * 7.0);
    float radius = max(0.065, px * density);
    float particle = length(fract(g) - (0.16 + 0.68 * hh.xy)) / radius;
    col += blue * step(0.87, hh.z) * exp(-particle * particle) * (0.08 + beams * 0.45);
  }
  fragColor = vec4(max(col, 0.0), 1.0);
}
