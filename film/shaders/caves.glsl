// Torchlight travels from a hand to a second, much smaller one beside it.
// Pigment and relief live on the same piece of stone as the camera moves.
#include <noise>
#include <sdf>
in vec2 vUv;
out vec4 fragColor;
const vec2 size = vec2(2.4, 1.2);

#ifdef WALL_BAKE
float hand(vec2 p) {
  float d = sdRoundBox(p, vec2(0.196, 0.20), 0.097);
  d = smin(d, sdTaper(p, vec2(-0.016, -0.07), vec2(0.006, -0.56), 0.165, 0.124), 0.046);
  d = smin(d, sdTaper(p, vec2(-0.15, 0.11), vec2(-0.278, 0.41), 0.045, 0.034), 0.03);
  d = smin(d, sdTaper(p, vec2(-0.058, 0.14), vec2(-0.117, 0.54), 0.051, 0.038), 0.024);
  d = smin(d, sdTaper(p, vec2(0.036, 0.16), vec2(0.066, 0.593), 0.051, 0.039), 0.03);
  d = smin(d, sdTaper(p, vec2(0.14, 0.115), vec2(0.23, 0.51), 0.051, 0.038), 0.032);
  d = smin(d, sdTaper(p, vec2(0.08, -0.12), vec2(0.39, 0.153), 0.11, 0.046), 0.056);
  return d;
}
float spray(vec2 p, float grain) {
  if (max(abs(p.x), abs(p.y)) > 1.0) return 0.0;
  float d = hand(p + 0.017 * gfbm(p * 17.0, 4));
  float density = smoothstep(-0.018, 0.016, d + 0.023 * grain);
  density *= 1.0 - smoothstep(0.012, 0.29, d + 0.15 * gfbm(p * 6.0, 5) + 0.13 * grain);
  return density * smoothstep(-0.5, -0.11, p.y + 0.17 * grain);
}
float stone(vec2 p) {
  vec2 q = rot2(-0.42) * p;
  float ridges = gfbm(q * vec2(6.0, 13.0), 6);
  float vein = abs(gfbm(q * vec2(2.0, 4.0) + 0.14 * ridges, 5) + 0.11);
  return 0.075 * ridges + 0.026 * gfbm(q * 34.0, 5) + 0.002 * gnoise(q * 328.0)
    - 0.009 * exp(-vein * 67.0) + 0.13 * gfbm(p * 2.4, 5);
}
void main() {
  vec2 p = (vUv - 0.5) * size;
  float grain = gfbm(p * 174.0, 3) + (hash12(floor(gl_FragCoord.xy)) - 0.5) * 0.75;
  float red = spray(rot2(0.17) * (p - vec2(0.04, -0.057)) / 0.5, grain);
  red = max(red, spray(rot2(-0.32) * (p - vec2(0.422, -0.096)) * vec2(-1, 1) / 0.305, grain));
  red = max(red, 0.48 * spray(rot2(-0.61) * (p - vec2(-0.58, 0.25)) / 0.41, grain));
  red = max(red, 0.32 * spray(rot2(0.45) * (p - vec2(0.86, 0.16)) / 0.48, grain));
  float h = stone(p);
  vec2 e = vec2(0.0014, 0);
  vec2 slope = (vec2(stone(p + e), stone(p + e.yx)) - h) / e.x;
  fragColor = vec4(h, slope * 0.21, red * saturate(0.97 + 0.52 * grain));
}
#else
uniform sampler2D uWall;
uniform vec3 uTorch;
uniform float uAspect, uTime, uProg;
vec4 wall(vec2 p) { return texture(uWall, 0.5 + p / size); }
void main() {
  vec2 p = centered(vUv, uAspect) * (1.07 - 0.25 * uProg);
  p.x += -0.15 + 0.32 * uProg;
  vec2 sight = vec2(-0.22 + 0.34 * uProg, -0.14) + 0.38 * p;
  vec2 q = p - sight * wall(p).r;
  vec4 rock = wall(q);
  vec3 n = normalize(vec3(-rock.gb, 1.0));
  vec3 delta = uTorch - vec3(q, rock.r);
  float dist = length(delta);
  vec3 l = delta / dist;
  float visibility = 1.0;
  for (int i = 0; i < 12; i++) {
    float travel = 0.003 * exp2(float(i) * 0.54);
    float gap = rock.r + l.z * travel - wall(q + l.xy * travel).r;
    visibility = min(visibility, smoothstep(-0.12, 0.21, (gap + 0.007) / travel));
  }
  float flame = 0.92 + 0.21 * gnoise(vec2(uTime * 7.0, 2.4)) + 0.09 * sin(uTime * 23.1);
  float light = flame * (0.1 + 0.9 * visibility) * max(0.0, dot(n, l) + 0.13) / (0.09 + dist * dist);
  vec3 ochre = vec3(0.15, 0.019, 0.006);
  vec3 chalk = vec3(0.48, 0.33, 0.25) * (0.86 + 2.2 * rock.r + 0.24 * gfbm(q * 48.0, 4));
  vec3 col = mix(chalk, ochre, rock.a) * (vec3(0.028, 0.027, 0.039) + vec3(1, 0.51, 0.21) * (0.085 + 0.48 * light));
  fragColor = vec4(col * smoothstep(0.0, 0.42, uTime), 1);
}
#endif
