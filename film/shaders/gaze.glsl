// Macro lens. One unit on the focal plane is an iris radius. The lids move
// with the head, the iris with the gaze, the reflections with the cornea.
#include <noise>
#include <stars>
#include <sdf>
in vec2 vUv;
out vec4 fragColor;
uniform float uAspect, uTime, uProg, uReturn, uLight;
uniform vec2 uRes, uDotPos;

float bell(float x) { return exp(-x*x); }

// Fibres between the collarette and the limbus. Sample around a cylinder so
// there is no join at the back of atan. Contraction gathers the fibres.
vec3 stroma(vec2 q, float pupil) {
  float r = length(q);
  vec2 dir = q / max(r, 0.001);
  float u = (r - pupil) / (1.0 - pupil);
  float warp = gfbm(q * 13.0, 4);
  float edge = 0.26 + 0.15 * gfbm(dir * 17.0, 4) + 0.06 * warp;
  float ridge = bell((u - edge) * 21.0);
  vec2 strand = rot2(0.028 * warp + 0.035 * sin(6.0 * u + dir.x * 4.0)) * dir;
  float fan = fbm(vec3(strand * 37.0, 6.0 * u), 4);
  float thread = vnoise(vec3(strand * 189.0, 9.0 * u));
  float crypts = gfbm(vec3(strand * 14.0, 3.0 * u), 4);
  float folds = sin(86.0 * u + 6.0 * warp + 6.0 * dir.x);
  float relief = 0.22 + 2.8 * fan * fan + 0.75 * (thread - 0.5) + 0.6 * crypts;
  relief *= 1.0 + 0.18 * folds * smoothstep(0.55, 0.95, u);
  relief *= smoothstep(0.01, 0.12, u) * (1.0 - smoothstep(0.72, 1.0, u));
  vec3 body = mix(vec3(0.10, 0.041, 0.016), vec3(0.24, 0.125, 0.042), fan);
  body = mix(body, vec3(0.067, 0.114, 0.121), smoothstep(0.23, 0.89, u + crypts * 0.46));
  body += vec3(0.15, 0.08, 0.028) * ridge;
  return vec3(0.005, 0.006, 0.008) + body * max(0.0, relief);
}

// A few overlapping fans of lashes. Parameterise by the height above
// their roots and sweep towards the outer corner as they curl.
float lashes(vec2 p, float above, float row, float px) {
  float h = above * row;
  if (h < -0.07 || h > 0.54) return 1.0;
  float f = h * (row > 0.0 ? 1.0 : 1.9);
  float x = p.x - (0.29 * p.x + 0.37) * f - 0.56 * f * f;
  float cell = floor(x * 16.0);
  float d = 1.0;
  for (int i = -2; i <= 2; i++) {
    float id = cell + float(i);
    vec3 rnd = hash31(id + 66.7 * row);
    float t = (f + 0.03 * rnd.z) / (0.18 + 0.31 * rnd.x);
    float dx = x - (id + rnd.y) / 16.0 - (rnd.z - 0.5) * f * 0.39;
    d = min(d, max(abs(dx) - (1.0 - t) * (0.008 + 0.011 * rnd.z), max(t - 1.0, -t) * 0.22));
  }
  return smoothstep(-px, px, d);
}

void main() {
  vec2 screen = centered(vUv, uAspect);
  float t = uTime;
  float radius = mix(0.34, 0.47, uProg) - uReturn * 0.079;
  float px = 1.0 / (uRes.y * radius);
  vec2 p = screen / radius + vec2(0.1 - 0.12 * uProg, 0.012 * sin(t * 2.1) - 0.14 * uReturn);
  p = rot2(-0.085) * p;
  float follow = smoothstep(-0.1, 0.42, t) + 0.12 * smoothstep(1.32, 1.48, t);
  vec2 gaze = vec2(-0.12 + 0.19 * follow, 0.09 + 0.07 * follow);
  gaze += 0.005 * vec2(sin(t * 6.3), cos(t * 4.3));
  vec2 q = (p - gaze) * vec2(1.01, 1.04);
  float r = length(q);
  float fire = (0.95 + 0.16 * sin(t * 9.1) * sin(t * 14.2) + 0.08 * sin(t * 19.0)) * (1.0 - 0.78 * uReturn);
  vec3 amber = vec3(1.0, 0.38, 0.112) * fire;
  vec3 sky = vec3(0.38, 0.61, 1.0);

  // The upper lid tracks the upward saccade, then closes into the cut to rock.
  float shut = (1.0 - uReturn) * smoothstep(0.945, 1.0, uProg);
  float b = p.x / 2.47;
  float curve = max(0.0, 1.0 - b*b);
  float lower = -0.73 * curve * (1.0 + 0.28 * b) - 0.045 + 0.08 * shut;
  float upper = mix((0.65 + 0.08 * follow) * curve * (1.0 - 0.32 * b), lower - 0.04, shut);
  float textureH = gfbm(p * vec2(14.0, 31.0), 4);
  float top = upper - p.y + textureH * 0.009;
  float bottom = p.y - lower + textureH * 0.014;
  float inside = min(top, bottom);
  float defocus = 0.006 + 0.016 * smoothstep(0.85, 2.1, abs(p.x));
  float aa = max(px, defocus);
  float light = exp(-1.4 * length((p - vec2(-1.1, -0.83)) * vec2(0.56, 1.0)));
  float pores = gfbm(p * 86.0, 3);
  float fold = bottom + 0.23 + 0.044 * textureH + 0.07 * sin(4.0 * p.x);
  float wrinkle = 1.0 - 0.69 * bell(fold / 0.025) - 0.58 * bell((top + 0.31 + 0.04 * textureH) / 0.06);
  vec3 col = (amber * (0.026 + light * 0.44) + sky * (0.016 + 0.035 * max(p.y, 0.0)));
  col *= max(0.1, 0.69 + 0.5 * textureH + 0.42 * pores) * wrinkle;
  col += amber * light * (0.16 + 0.14 * textureH) * bell((bottom + 0.09) / 0.058);
  col *= 1.0 - 0.89 * bell((top + 0.04) / 0.078);

  if (inside > -aa) {
    // Sclera, warm at the inner corner. The raised rim casts a soft shadow.
    float side = smoothstep(0.85, 2.6, r);
    vec3 white = mix(vec3(0.18, 0.185, 0.19), vec3(0.08, 0.028, 0.018), side);
    float veins = abs(gfbm(p * vec2(3.0, 15.0) + 0.18 * textureH, 5));
    white.gb *= 1.0 - 0.32 * side * bell(veins * 24.0);
    white *= (0.42 * sky + amber * light * 2.6);
    float pupil = 0.43 + 0.075 * smoothstep(0.28, 2.7, t) + 0.01 * sin(2.4 * t);
    vec3 iris = stroma(q, pupil) * (0.54 * sky + amber * (0.68 + 0.4 * q.x));
    iris = mix(vec3(0.001), iris, smoothstep(-0.008, 0.008, r - pupil + 0.009 * textureH));
    vec3 eye = mix(iris, white, smoothstep(0.94, 1.12, r + textureH * 0.034));
    eye *= (0.09 + 0.91 * smoothstep(-0.03, 0.61, top)) * smoothstep(-0.1, 0.23, bottom);

    // Reflected night sky on the convex cap, with the bright train fading and
    // the wavering reflection of the hearth below. The stars stay in focus.
    vec3 n = normalize(vec3(q, sqrt(max(0.01, 2.1 - dot(q, q)))));
    vec2 field = reflect(vec3(0.0, 0.0, -1.0), n).xy * 0.54;
    vec2 mw = rot2(-0.45) * field + vec2(0.0, -0.055);
    float haze = fbm(mw * vec2(11.0, 29.0), 6);
    float dust = fbm(mw * vec2(24.0, 62.0) + 4.2, 5);
    float bandLight = bell((mw.y + 0.04 * haze) / 0.135) * (0.25 + 2.9 * haze * haze);
    vec3 reflection = sky * (0.016 + 0.11 * bandLight * smoothstep(0.32, 0.74, dust));
    reflection += starField(field, px * 0.7, t, 8.0, 0.47 + 0.87 * bandLight);
    float flame = fbm(vec2(field.x * 67.0, field.y * 18.0 - t * 3.5), 4);
    reflection += amber * bell((field.x + 0.27) * 17.0) * bell((field.y + 0.25 - 0.12 * flame) * 19.0) * flame * 5.0 * (1.0 - uReturn);
    vec2 head = vec2(0.13, 0.10) + t * vec2(0.67, -0.21);
    float trail = sdSegment(field, head - vec2(0.37, -0.116), head);
    float path = length(field - head);
    reflection += sky * exp(-4.2 * t) * (1.0 - uReturn)
      * (0.88 * exp(-trail * 125.0 - path * 6.0) + 7.0 * exp(-path * 89.0));
    float glint = length(screen - uDotPos);
    reflection += sky * (5.0 * bell(glint / 0.004) + 0.64 * exp(-glint * 78.0));
    eye += reflection * (1.0 - smoothstep(0.77, 1.15, r)) * smoothstep(0.0, 0.13, inside);
    // A broken, wet glint along the lower meniscus.
    eye += (sky * 0.15 + amber * light * 1.25) * bell((bottom - 0.026) / aa) * vnoise(vec2(p.x * 33.0, t * 0.17)) * (0.6 + 0.6 * sin(5.0 * p.x));
    col = mix(col, eye, smoothstep(-aa, aa, inside));
  }
  col *= 0.11 + 0.89 * lashes(p, -top - 0.04, 1.0, aa + 0.009);
  col *= 0.36 + 0.64 * lashes(p, bottom + 0.1, -1.0, aa + 0.008);
  col *= 1.0 - 0.76 * smoothstep(1.3, 2.55, length(p));
  fragColor = vec4(max(col, 0.0) * uLight * (1.0 - shut), 1.0);
}
