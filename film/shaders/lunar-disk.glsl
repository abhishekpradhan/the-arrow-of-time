// A short, accelerated reconstruction, after the SPH cut. A differentially
// rotating volume of hot silicate vapour and fines in the Moon's rotating frame.
#include <noise>
#include <camera>
in vec2 vUv;
out vec4 fragColor;
uniform float uAspect, uTime, uGrow, uClear;
uniform vec3 uMoon;
uniform float uRadius;

float front(vec3 ro, vec3 rd, float radius) {
  float b = dot(ro, rd);
  float h = b*b - dot(ro,ro) + radius*radius;
  return h > 0.0 && b < 0.0 ? -b - sqrt(h) : 100.0;
}
void main() {
  vec3 rd = camRay(centered(vUv,uAspect));
  vec3 ro = uCamPos;
  float nearT = max(0.0,front(ro,rd,4.55));
  float farT = min(-2.0*dot(ro,rd)-nearT, min(front(ro,rd,1.0),front(ro-uMoon,rd,uRadius)));
  float h = .24 - .105 * uGrow;
  if (abs(rd.y)>0.0001) {
    vec2 limits = (vec2(-h,h)-ro.y)/rd.y;
    nearT = max(nearT,min(limits.x,limits.y));
    farT = min(farT,max(limits.x,limits.y));
  }
  if (farT<=nearT) { fragColor=vec4(0); return; }
  const int N = 38;
  float dt = (farT-nearT)/float(N);
  float t = nearT + dt*hash12(gl_FragCoord.xy);
  float tr = 1.0;
  vec3 light = vec3(0);
  for (int i=0;i<N;i++,t+=dt) {
    vec3 p = ro + t*rd;
    float r = length(p.xz);
    float envelope = smoothstep(1.05,1.47,r) * (1.0 - smoothstep(3.32,4.5,r));
    if (envelope<0.002) continue;
    float turn = uTime * (1.6/(r*sqrt(r)) - 0.214);
    vec2 q = mat2(cos(turn),sin(turn),-sin(turn),cos(turn))*p.xz;
    float N1 = vnoise(vec3(q*2.5, 9.0*r));
    float N2 = vnoise(vec3(q*5.1, 41.0*r + N1*4.0));
    float mid = 0.048*(N1-0.5) + 0.015*(N2-0.5);
    float y = (p.y - mid) / h;
    float mist = exp(-5.4*abs(y)) * (1.0-smoothstep(0.7,1.0,abs(y)));
    float d = length(p-uMoon);
    float gap = mix(1.0, smoothstep(0.27,1.58,d),uGrow);
    float fall = 1.0 - 0.995*uClear;
    float density = envelope*gap*fall*mist*(0.048 + 0.75*N1*N1 + 2.6*N2*N2*N2);
    float opacity = 1.0 - exp(-dt*density*2.1);
    float rim = exp(-abs(d-uRadius)*6.0);
    vec3 emit = vec3(0.46,0.071,0.012) + vec3(1.8,0.69,0.15)*(N2*N1 + 2.2*rim);
    light += tr*emit*opacity;
    tr *= 1.0-opacity;
  }
  fragColor=vec4(light,1.0-tr);
}
