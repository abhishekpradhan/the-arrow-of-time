// A low, submerged dolly past laminated stromatolites. The living surface
// glints green above older sediment. Gas collects there and lifts away.
#include <noise>
in vec2 vUv;
out vec4 fragColor;
uniform float uAspect, uTime, uProg;
uniform vec2 uRes;
const vec3 amber = vec3(1.0,0.73,0.34);
const vec3 jade = vec3(0.124,0.55,0.41);
const vec3 water = vec3(0.008,0.112,0.121);

float light(vec2 p, float t) {
  vec2 w = p * vec2(5.0, 12.0);
  float n = gfbm(w + vec2(t*0.31,0),3);
  float c = gnoise(w*1.73 + n + vec2(0.0,t*0.29));
  return exp(-abs(n)*18.0) + exp(-abs(c)*14.0)*0.45;
}

// Curved sediment bands follow each dome. Out-of-focus mounds in front
// travel faster than the ones seen through the sunlit water.
float cap(vec2 q, float seed) {
  return q.y - sqrt(max(0.0, 1.0-q.x*q.x)) + 1.55*max(abs(q.x)-0.985,0.0)
    + 0.135*gfbm(q*3.3 + seed,5) + 0.023*gnoise(q*47.0 + seed);
}
void mound(inout vec3 col, vec2 p, vec2 at, vec2 radius, float seed, float mist, float blur) {
  vec2 q = (p-at) / radius;
  if (abs(q.x)>1.34 || q.y>1.24) return;
  float d = cap(q,seed);
  if (d>blur) return;
  float z = sqrt(max(0.0,1.0-dot(q*vec2(0.96,0.85),q*vec2(0.96,0.85))));
  float fleck = gfbm(q*41.0+seed,4);
  vec3 n = normalize(vec3(q.x, q.y, z) + vec3(fleck, 0.6*gnoise(q*24.0),0)*0.58);
  float bands = gnoise(vec2(q.x*2.5+seed, (q.y+0.37*q.x*q.x+0.047*fleck)*25.0));
  vec3 stone = mix(vec3(0.068,0.035,0.021),vec3(0.43,0.25,0.099),smoothstep(-0.47,0.41,bands));
  float fuzz = smoothstep(-0.48,-0.17,d + 0.33*fleck);
  vec3 living = mix(vec3(0.056,0.164,0.046),vec3(0.53,0.74,0.14),smoothstep(-0.28,0.49,fleck));
  float key = max(dot(n, normalize(vec3(0.60,0.45,-0.53))),0.0);
  vec3 mat = mix(stone,living,fuzz)*(0.128 + 0.30*fleck + key*(0.75+light(p,uTime)));
  mat += vec3(0.65,0.86,0.31)*exp(-abs(d)*32.0)*max(0.0,key)*(0.58+fleck);
  mat = mix(mat, water*0.98, mist);
  col = mix(col,mat,1.0-smoothstep(-blur,blur,d));
}

void bubble(inout vec3 col, vec2 p, vec2 at, float radius, float age, float soften) {
  vec2 q = (p-at)/max(radius, 1e-6);
  if (abs(q.x)>1.4 || abs(q.y)>1.4) return;
  q.y *= 1.045 + 0.075*sin(age*9.0);
  float r = length(q);
  float aa = min(0.45, soften + 0.95/(radius*uRes.y));
  // Total internal reflection at the rim, a bright image of the surface
  // below centre and the much smaller specular image of the sun above.
  vec3 glass = col * (0.55+0.43*r);
  glass += vec3(0.27,0.58,0.42)*(1.0-smoothstep(-0.88,0.3,q.y));
  glass += vec3(0.81,0.92,0.62)*exp(-abs(r-0.89)*14.0)*(0.33+0.6*max(q.y,0.0));
  glass += vec3(1,0.93,0.67)*3.2*exp(-length(q-vec2(0.39,0.57))*8.3);
  glass += amber*0.64*exp(-abs(r-0.72)*14.0)*(1.0-smoothstep(-0.65,0.0,q.y));
  col = mix(col,glass,1.0-smoothstep(1.0-aa,1.0+aa,r));
}
void main(){
  vec2 p = centered(vUv,uAspect);
  float t = uTime;
  float slide = 0.047*(t-3.2);
  vec2 source = vec2(0.39-slide*0.21,0.49);
  vec2 v = p-source;
  float ray = v.x/max(-v.y,0.058);
  float fan = fbm(vec2(ray*6.2,t*0.295),5);
  float pool = 1.0/(1.0+12.0*dot(v,v));
  vec3 beam = mix(jade,vec3(1,0.86,0.46),pool);
  vec3 col = water*(0.82+0.66*p.y);
  col += beam*pool*(0.28+fan*fan*3.4+0.58*vnoise(vec2(ray*42.0, t*0.4)));
  col += amber * 0.24 * light(v/max(0.07,-v.y)*0.29,t)*smoothstep(0.21,0.42,p.y);
  for(int i=0;i<10;i++){
    float j = float(i);
    vec3 k = hash31(j+2.);
    mound(col,p,vec2(-1.08+0.24*j-slide*0.42,-0.396+0.09*k.z),vec2(0.173+0.21*k.x,0.26+0.165*k.y),j,0.82,0.045);
  }
  vec2 q = p + vec2(slide,0.033*uProg);
  mound(col,q,vec2(0.78,-0.38),vec2(0.46,0.41),1.5,0.46,0.016);
  mound(col,q,vec2(-0.65,-0.5),vec2(0.58,0.38),3.2,0.32,0.019);
  mound(col,q,vec2(0.082,-0.433),vec2(0.527,0.353),0.4,0.053,0.004);
  for(int i=0;i<41;i++){
    vec3 h = hash31(float(i)+12.4);
    float age = fract(0.24*t + h.x);
    float x = (h.y-0.48)*0.62;
    float r = 0.003 + 0.015*h.z*h.z;
    float y = -0.085 - 0.68*x*x + r;
    float rise = max(age-0.31, 0.0);
    vec2 b = vec2(x+0.082, y) + vec2(rise*(0.08+0.048*sin(14.0*age+h.y*12.0)),rise*rise*1.85);
    bubble(col,q,b,r*smoothstep(-0.1,0.31,age),age,0.08);
  }
  float rise = max(t-2.83,0.0);
  bubble(col,q,vec2(0.235+rise*0.044+0.019*sin(rise*3.7),-0.096+rise*rise*0.060),
    0.011+0.038*smoothstep(0.0,3.7,t),t,0.025);
  mound(col, p+vec2(1.7*slide,0), vec2(0.62,-0.782),vec2(0.71,0.55),3.95,0.08,0.057);
  for(int i=0;i<3;i++){
    float j=float(i);
    vec2 g = p*(47.0-16.0*j) + vec2(t*(0.17+j*0.12),-0.34*t);
    vec3 h = hash32(floor(g)+4.2);
    vec2 d = fract(g)-0.17-0.66*h.xy;
    col += beam*step(0.87,h.z)*exp(-dot(d,d)*205.0)*(0.09+pool*0.8);
  }
  fragColor=vec4(max(col,0.0),1);
}
