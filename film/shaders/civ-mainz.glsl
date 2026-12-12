// Mainz. Window light moves over a decorated page, after the rubricator’s work.
#include <arrow-of-time/civ-common>
uniform sampler2D uPage;
vec3 scene(vec2 p) {
  float shade = 0.5 + 0.5 * cos(1.48 * uT);
  vec2 q = rot2(0.18) * p;
  vec2 uv = vec2(0.187+0.035*uT,0.119+0.012*uT)
          + vec2(q.x,-q.y)*vec2(0.237,0.212)/(1.0+0.49*q.y);
  float fibre = gfbm(uv*vec2(817.,1400.),4);
  float stain = gfbm(uv*27.,4);
  float focus = abs(q.y + 0.10 - 0.054*uT);
  float corner = smoothstep(0.15,0.48,p.x-0.7*p.y)*smoothstep(0.02,0.22,-p.y);
  float lod = log2(1.0+focus*focus*79.0+corner*31.0);
  vec2 ink = textureLod(uPage, uv + 0.00012*fibre, lod).rg;
  float letter = clamp(ink.r - ink.g,0.,1.);
  vec3 paper = vec3(0.95,0.73,0.46)*(0.84+0.10*fibre+0.105*stain);
  vec3 pigment = mix(vec3(0.017,0.009,0.007),paper,ink.g);
  pigment += vec3(0.65,0.026,0.006) * letter * (0.87+0.26*fibre);
  float shadow = smoothstep(-0.12,0.08,q.y - 0.29*q.x + 0.31 - 0.24*shade);
  float sun = exp(-1.3*abs(q.x + q.y * 1.34 - uT*0.21 + 0.28));
  vec3 light = vec3(0.06,0.083,0.122) + vec3(1.58,1.05,0.54)*shadow*sun;
  light *= 1.0 - 0.79 * corner;
  return pigment * light + vec3(0.07,0.032,0.011) * shadow*sun*sun;
}
