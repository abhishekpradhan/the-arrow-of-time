// The projected optical-depth field comes from the SPH parcels. Resolve its edges
// as one surface. Fine structure below the simulation resolution is illustrative.
#include <noise>
in vec2 vUv;
out vec4 fragColor;
uniform sampler2D uMelt;
uniform vec2 uAt;
uniform float uAspect, uAge;

void main() {
  vec4 base = texture(uMelt, vUv);
  if (base.a < 0.001) { fragColor = base; return; }
  vec2 px = vec2(1.0/uAspect,1.0);
  vec2 p = (vUv-uAt)/px;
  // Shear the crust into long ribbons, travelling with the remnant.
  vec3 w = vec3(p.x*13.0 - uAge*0.54, p.y*24.0 - p.x*4.0, uAge*0.48);
  float billow = gfbm(w, 4);
  float eddy = gfbm(w.yzx*2.5 + billow, 4);
  float crust = gfbm(w*3.9 + 1.5*billow + 0.57*eddy, 4);
  vec2 uv = vUv + 0.009 * px * vec2(eddy,billow);
  vec4 f = texture(uMelt, uv);
  float a = mix(base.a, f.a, 0.82);
  vec3 c = mix(base.rgb, f.rgb, 0.82);
  float thick = smoothstep(0.05,0.82,a);
  float heat = 0.74*billow + 0.39*eddy + 0.36*crust;
  float fissure = 1.0 - smoothstep(0.01,0.028,abs(heat+0.08));
  float plate = smoothstep(-0.06,0.12,-heat+0.12);
  vec3 hot = vec3(1.0,0.34,0.068);
  c *= vec3(0.88,0.67,0.59) * (1.0 + 0.7 * heat) * mix(vec3(1),vec3(0.08,0.023,0.009),plate);
  c += a * thick * hot * (0.028 + 1.9*fissure + max(heat,0.0)*1.25);
  vec2 ds = 0.005 * px;
  float rim = max(texture(uMelt, uv + ds).a - texture(uMelt, uv - ds).a,0.0);
  c += rim * a * vec3(1.5,0.68,0.26);
  fragColor = vec4(c * (0.49 + 0.41*thick),a);
}
