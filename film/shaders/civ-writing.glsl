// Sumer, c. 2600 BCE. A travelling macro of a reed cutting into damp clay.
#include <arrow-of-time/civ-common>
const vec2 HALF = vec2(5.4, 3.9);
const float LINE = 1.25;
const float PENLINE = 1.0;
float PEN;

float wedge(vec2 q, vec2 c, vec2 d, float len, float w) {
  vec2 r = q - c;
  float u = dot(r, d), v = abs(dot(r, vec2(-d.y, d.x)));
  float headLen = w * 0.8;
  if (u < -headLen || u > len) return 0.0;
  float halfw = u < 0.0 ? w * 0.5 * (1.0 + u / headLen) : w * 0.5 * (1.0 - u / len);
  halfw = max(halfw, 0.0);
  float axisDepth = u < 0.0 ? 0.13 * (1.0 + 0.6 * u / headLen) : 0.13 * (1.0 - 0.75 * u / len);
  float across = 1.0 - v / max(halfw, 1e-3);
  return axisDepth * smoothstep(0.0, 0.35, across) * (0.4 + 0.6 * across);
}

// Sign s on line l, built as scribes built them: horizontal wedges, a vertical or two, sometimes
// a corner wedge or a diagonal. Lines run down the tablet (w increases downwards).
float glyph(vec2 q, float l, float s, float x0) {
  vec4 h = hash43(vec3(l, s, 3.0));
  float z0 = l * LINE;
  float dep = 0.0;
  float nh = floor(h.x * 3.99), nv = floor(h.y * 2.99);
  if (nh + nv < 1.0) nh = 2.0;
  for (int i = 0; i < 3; i++) {
    if (float(i) >= nh) break;
    float z = z0 + (float(i) - 0.5 * (nh - 1.0)) * 0.24;
    dep = max(dep, wedge(q, vec2(x0 + 0.12, z), vec2(1.0, 0.0), 0.42 + 0.12 * h.z, 0.24));
  }
  for (int i = 0; i < 2; i++) {
    if (float(i) >= nv) break;
    dep = max(dep, wedge(q, vec2(x0 + 0.66 + 0.17 * float(i), z0 - 0.36), vec2(0.0, 1.0), 0.62, 0.22));
  }
  if (h.w > 0.6) dep = max(dep, wedge(q, vec2(x0 + 0.42, z0 + 0.02), normalize(vec2(0.8, -1.0)), 0.06, 0.26));
  else if (h.w < 0.2) dep = max(dep, wedge(q, vec2(x0 + 0.1, z0 - 0.3), normalize(vec2(1.0, 1.0)), 0.5, 0.2));
  return dep;
}

// Height of the tablet's face at (u, w): a gently domed pillow, ruled lines, the signs.
float surface(vec2 q) {
  vec2 a = abs(q) / HALF;
  float h = 0.3 * (1.0 - a.x * a.x) * (1.0 - a.y * a.y);
  float rule = abs(fract(q.y / LINE + 0.5) - 0.5) * LINE;
  h -= 0.03 * smoothstep(0.035, 0.0, rule - 0.55);
  float l = floor(q.y / LINE + 0.5);
  if (abs(l) <= 2.0 && abs(q.x) < HALF.x - 0.45 && l <= PENLINE) {
    float s0 = floor(q.x + 6.0);
    float dep = 0.0;
    for (int j = -1; j <= 0; j++) {
      float s = s0 + float(j);
      float x0 = s - 6.0;
      if (l == PENLINE && x0 > PEN - 0.1) continue;
      dep = max(dep, glyph(q, l, s, x0));
    }
    h -= dep;
  }
  return h + 0.009 * gnoise(q * 5.0) + 0.002 * gnoise(q * 29.0);
}


vec3 scene(vec2 p) {
  // Move the camera along the row. Stall the reed at each impression.
  float phase = (uGTime * 13.0 + PI) / (2.0 * PI);
  float lift = 0.5 - 0.5 * cos(phase * 2.0 * PI);
  float track = (uT - 1.3) * 2.07;
  float x = track + smoothstep(0.16,0.82,fract(phase)) - fract(phase);
  PEN = x + 0.34;
  vec2 r = rot2(-0.16) * p;
  vec2 q = r * vec2(3.48,-4.28) / (1.0 + 0.4*r.y) + vec2(track*0.79, 0.94);
  q += 0.012 * vec2(gnoise(q * 6.0), gnoise(q*5.0 + 7.0));
  vec2 e = vec2(0.013,0);
  float h = surface(q);
  vec3 n = normalize(vec3(surface(q-e)-surface(q+e),surface(q+e.yx)-surface(q-e.yx),2.0*e.x));
  vec3 light = normalize(vec3(-0.8,0.45,0.32));
  float grit = gfbm(q*38.0,4);
  float wet = max(0.0, dot(n,normalize(light+vec3(0,0,1))));
  vec3 col = vec3(0.61,0.282,0.124)*(0.96 + 0.13*grit + 0.16*gnoise(q*2.0))
      * (vec3(0.075,0.109,0.18)+2.2*max(0.0,dot(n,light)));
  col *= smoothstep(-0.16,0.13,h)*0.8+0.2;
  col += vec3(1.0,0.74,0.43)*0.6*pow(wet,38.0);
  vec2 tip = vec2(x+0.16,1.21);
  vec2 v = q - tip;
  float penumbra = sdTaper(v, vec2(0.08*lift,0), vec2(3.1,1.27),0.082,0.33);
  col *= 0.27+0.73*smoothstep(-0.1,0.14+0.2*lift,penumbra);
  col *= 1.0-0.72*exp(-length(v)*6.0)*(1.0-lift);
  // Bevel, outer fibres and polished edge of the reed.
  vec2 dir = normalize(vec2(1.25,-1.0));
  v += vec2(-0.04,0.24)*lift;
  float u = dot(dir,v), y = dot(vec2(-dir.y,dir.x),v);
  float width = 0.038+0.135*smoothstep(0.0,0.5,u)+0.04*u;
  float d = max(abs(y)-width,-u-0.015);
  float w = y / max(0.02,width);
  vec3 reed = vec3(0.52,0.26,0.079)*(0.19+0.09*gnoise(vec2(u*2.,y*114.))
    + 0.65 * exp(-4.0*abs(w+0.62)) + 0.72*smoothstep(0.48,0.0,u+0.7*y));
  col = mix(col,reed,smoothstep(0.009,-0.009,d));
  return col * (1.38 - smoothstep(0.03,1.28,length(p+vec2(0.36,-0.12))));
}
