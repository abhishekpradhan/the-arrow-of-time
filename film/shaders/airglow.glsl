// Lights in the upper atmosphere, in Earth radii. Trace a ribbon in latitude
// from the near edge of the luminous shell to the ground or the far limb.
#include <noise>
#include <camera>
in vec2 vUv;
out vec4 fragColor;
uniform float uTime, uAspect;
void main() {
  vec3 ray = camRay(centered(vUv,uAspect));
  float b = -dot(uCamPos, ray), d2 = dot(uCamPos,uCamPos)-b*b;
  float sec = 1.055*1.055 - d2;
  if (sec < 0.0) discard;
  float dt = sqrt(sec);
  float nearT = b - dt;
  float farT = d2 < 1.0 ? b - sqrt(1.0-d2) : b + dt;
  vec3 col = vec3(0.0);
  const int N = 42;
  float ds = (farT-nearT)/float(N);
  for (int i=0; i<N; ++i) {
    vec3 p = uCamPos + ray * (nearT + (float(i)+0.5)*ds);
    float r = length(p);
    float h = r - 1.0;
    vec3 q = p/r;
    float x = atan(q.x,q.z);
    float band = 0.766 + 0.045*sin(11.0*x - 0.24*uTime)
      + 0.018*gfbm(vec2(21.0*x,0.18*uTime),4);
    float fold = (q.y - band + 0.18*h)*103.;
    float curtain = exp(-abs(fold)) + 0.4*exp(-abs(fold+2.2));
    float striae = 0.85 + 0.64*gfbm(vec2(x*157.0-0.55*uTime,h*5.0),3);
    vec3 tint = mix(vec3(0.058,1.,0.61),vec3(0.53,0.21,0.81),smoothstep(0.016,0.044,h));
    float glow = smoothstep(0.012,0.017,h)*exp(-max(h-0.017,0.)*87.);
    col += tint * glow * striae * curtain * ds * 10.8;
  }
  col += vec3(0.027,0.065,0.14)*exp(-abs(d2-1.018)*178.);
  fragColor = vec4(col,0.);
}
