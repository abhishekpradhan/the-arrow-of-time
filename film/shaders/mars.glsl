// Low sun in a Martian canyon. At first just a blue point in the dust, then
// the ground resolves, two travellers, the lights on the other side of the valley.
// A slow crane into the sky keeps the same skyline through the change of era.
#include <figures>
#include <illustration>
in vec2 vUv;
out vec4 fragColor;
uniform float uAspect, uDay, uTrack, uTilt, uSunset, uWalk;
uniform vec2 uRes;

const vec3 sand = vec3(0.94,0.322,0.12);
const vec3 basalt = vec3(0.022,0.012,0.021);
const vec3 light = vec3(1.0,0.74,0.42);
float px;
vec2 sun;

float escarpment(float x, float seed) {
  // An uneven plateau, a steep cap of hard stone and a fan of loose scree.
  float n = gfbm(vec2(x*3.7,seed),6);
  float h = smoothstep(-0.04,0.43,n);
  float scarp = smoothstep(0.32,0.74,h+0.09*gnoise(vec2(93.*x,seed)));
  return 0.052*h + 0.079*scarp + 0.023*n;
}
vec3 ridge(vec3 col, vec2 p, float layer) {
  float k = layer;
  float x = p.x + uTrack * (0.01 + k*k*0.004);
  float seed = 31.5+3.93*k;
  float side = smoothstep(0.08,0.83,abs(x-0.085));
  float rock = escarpment(x,seed);
  float base = -0.004-k*0.029 + 0.14 * side * side + 0.052*gnoise(vec2(3.4*x,seed+3.1));
  float top = base + rock * (0.34+side*1.44);
  float gap = top-p.y + 0.003*gnoise(vec2(160.*x,seed));
  if (gap < -px) return col;
  vec2 v = vec2(x,p.y);
  // Cut channels down the cliffs across beds of varying thickness.
  float s = gfbm(v*vec2(6.,4.)+seed,4);
  float ravine = gfbm(v*vec2(75.,10.) + vec2(0.12*s,seed),5);
  float strata = gfbm(v*vec2(14.,200.)+vec2(seed,s*2.),4);
  float dif = smoothstep(0.11,0.58,ravine+0.17*strata) * smoothstep(0.,0.034,rock);
  vec3 c = mix(basalt,sand*(0.22+0.24*s),dif);
  c += sand * (0.062+0.06*strata+0.069*s)*smoothstep(0.02,0.09,gap);
  c += light * (0.2 + 0.11*ravine) * exp(-gap*940.);
  vec3 air = mix(sand,vec3(0.8,0.68,0.53),exp(-abs(x-sun.x)*3.2));
  float haze = 0.78*exp(-k*0.51)+0.24*smoothstep(top,base-0.035,p.y);
  haze *= (1.2-0.47*side)*(0.83+0.26*s);
  return mix(col,mix(c,air,min(1.,haze)),cover(-gap,px));
}

// The metal shells and lamps of the settlement, seen through blowing dust.
vec3 settlement(vec3 col, vec2 p) {
  float d = 1.0, lamps = 0.;
  vec3 c = vec3(0.0);
  float aim = 0.27;
  vec2 q = p - vec2(aim-0.106*uTrack,-0.108);
  if (abs(q.x)>0.39 || abs(q.y)>0.16) return col;
  for (int i=0; i<7; i++) {
    float f = float(i);
    vec3 h = hash31(f+11.);
    float width = i==3 ? 0.09 : 0.021+0.028*h.z;
    vec2 r = q - vec2((f-3.)*0.082+0.025*h.y,h.x*0.018);
    float dome = max(sdEllipse(r,vec2(width,width*0.77)), -r.y);
    if (dome < d) {
      float arc = asin(clamp(r.x/width,-1.,1.));
      float rib = smoothstep(0.76,1.,cos(arc*21.0));
      float shine = exp(-abs(arc+0.52)*13.0);
      c = vec3(0.114,0.06,0.043) + light * (0.08+0.23*saturate(-arc)+0.7*shine)*(1.-0.64*rib);
      c += light*exp(-abs(dome)*470.)*0.8;
    }
    d = min(d,dome);
    float low = sdBox(r-vec2(0.0,0.005),vec2(width+0.007,0.009));
    if (low < d) c = vec3(0.09,0.042,0.034);
    d = min(d,low);
    float mast = 0.055+0.082*h.z;
    vec2 post = r - vec2(width,mast);
    d = min(d,sdTaper(post,vec2(0.),vec2(0.,-mast),0.0006,0.002));
    lamps += exp(-length(post)*420.) * (0.6+0.4*sin(17.*f+uTrack*31.));
    float slit = abs(r.y-0.006);
    lamps += smoothstep(0.0027,0.,slit) * step(abs(r.x),width) * step(0.43,hash11(floor(160.*r.x)+f));
  }
  col = mix(col, c + sand*0.135, cover(d,px));
  return col + light*lamps*2.0;
}

float ledge(float x) {
  return -0.181 - 0.08*x + 0.018*gfbm(vec2(6.3*x,2.3),5) + 0.003*gnoise(vec2(x*120.,1.));
}

vec3 walker(vec3 col,vec2 p,float x,float height,float stride) {
  // One has stopped on the ridge. The other catches up and turns to the light.
  float f = uWalk*2.36;
  vec2 base = vec2(x,ledge(x)-0.003);
  vec2 q = (p-base) / height;
  if (max(abs(q.x),abs(q.y-0.4))>0.75) return col;
  Pose a = standPose(sin(uWalk*3.7),0.15);
  if (stride > 0.0) {
    a = walkPose(f,0.153*stride);
    a.neck = mix(standPose(sin(uWalk*3.7),0.15).neck, a.neck, stride);
    a.head = mix(standPose(sin(uWalk*3.7),0.15).head, a.head, stride);
    a.footN.x += (1.-stride)*(-0.065);
    a.footF.x += (1.-stride)*0.035;
  }
  a.footN.y = 0.036+0.074*stride*max(0.,cos(f));
  a.footF.y = 0.036+0.074*stride*max(0.,-cos(f));
  a.handN = a.neck + vec2(0.074-0.108*stride*sin(f),-0.34);
  a.handF = a.neck + vec2(0.17+0.118*stride*sin(f),-0.28);
  float d = sdFigure(q,a,vec4(0),1.26)-0.012;
  float pack = sdRoundBox(q-a.neck+vec2(0.118,0.111),vec2(0.065,0.16),0.027);
  d = min(d,pack);
  vec2 face = q-a.head;
  float helmet = length(face)-0.109;
  d = min(d,helmet);
  vec2 grad = normalize(vec2(dFdx(d),dFdy(d))+1e-6);
  float rim = max(dot(grad,normalize(sun-p)),0.0);
  vec3 suit = mix(vec3(0.008,0.012,0.019),vec3(0.14,0.087,0.052),rim*rim);
  suit += light * 1.65 * rim*exp(-abs(d)*97.);
  if (helmet < -0.012 && face.x > -0.018) {
    suit = vec3(0.045,0.023,0.018)+light*1.7*exp(-length((face-vec2(0.065,0.029))*vec2(1,1.8))*42.);
    suit += vec3(0.55,0.42,0.3)*smoothstep(-0.01,0.08,face.y);
  }
  suit += vec3(0.8,0.27,0.09)*exp(-length(q-a.neck+vec2(0.155,0.06))*63.);
  return mix(col,suit,cover(d,px/height));
}

void main() {
  vec2 screen = centered(vUv,uAspect);
  vec2 p = screen*(0.81+0.26*uTrack)+vec2(0.,uTilt*0.45);
  px = (0.81+0.26*uTrack) / uRes.y;
  sun = vec2(0.148*uTrack,0.015 + uSunset*0.129);
  float r = length(p-sun);
  float horizon = exp(-abs(p.y)*4.8);
  float veil = gfbm(p*vec2(3.,13.)+vec2(uTrack*0.53,1.),6);
  float dust = max(0.0,0.64+veil*0.51);
  vec3 blue = vec3(0.36,0.61,0.88);
  vec3 sky = mix(vec3(0.155,0.043,0.073),sand*1.5,horizon*dust);
  sky += vec3(0.63,0.23,0.092)*dust*0.28;
  sky = mix(sky,blue*1.45,exp(-4.8*r));
  sky += vec3(0.54,0.78,1.) * (exp(-12.*r)*2. + exp(-48.*r)*4.);
  vec3 col = sky + vec3(1.,0.97,0.89)*7.*smoothstep(0.036,0.033,r);
  for (int i=0;i<5;i++) col = ridge(col,p,float(i));
  float plain = -0.1+0.018*gfbm(vec2(p.x*3.,4.),4);
  float depth = plain-p.y;
  vec2 g = p+vec2(uTrack*0.1,0.);
  float flow = gfbm(g*vec2(4.,109.),5);
  vec3 soil = mix(basalt,sand*0.91,0.49+0.27*flow);
  col = mix(col,soil,cover(-depth,px));
  col = settlement(col,p);
  vec2 wind = vec2(6.*p.x + uTrack*2.3,51.*p.y);
  float mist = gfbm(wind+0.67*gfbm(wind*1.6,3),5);
  col = mix(col,light*1.13,clamp(0.48+0.32*mist,0.,1.)*exp(-abs(depth-0.008)*28.));
  // Close rocks travel across the lens faster than the facing wall.
  vec2 q = p + vec2(uTrack*0.38,0.);
  float cliff = min(q.y-ledge(q.x),0.29+q.x + 0.27*q.y+0.084*gfbm(q*8.3,5));
  float grit = gfbm(q*vec2(97.,163.),4);
  vec3 rock = basalt*(0.78 + 0.57*grit) + sand * exp(-abs(cliff)*44.) * (0.105 + 0.12*grit);
  col = mix(col,rock,cover(cliff,px));
  float shadow = max(exp(-abs(q.x-0.26-0.48*(p.y-ledge(0.26)))*41.),
    exp(-abs(q.x+0.086-0.027*uWalk-1.1*(p.y-ledge(-0.086+0.027*uWalk)))*52.));
  col *= 1.-0.85*shadow*smoothstep(0.,0.008,-cliff);
  col = walker(col,q,-0.086+0.027*uWalk,0.111,1.-smoothstep(7.7,9.4,uWalk));
  col = walker(col,q,0.26,0.141,0.);
  col += light * (0.033+0.016*mist)*exp(-abs(cliff)*31.);
  // Particles blowing low across the ledge.
  vec2 cell = p * vec2(21.,43.) + vec2(9.4*uTrack,-0.8*uTrack);
  vec3 j = hash32(floor(cell) * 13.83 + vec2(91.,57.));
  col += light * 0.24*step(0.57,j.z)*exp(-length((fract(cell)-0.5-(j.xy-0.5)*0.75)*vec2(1.,0.76))*27.)*
    smoothstep(-0.32, -0.1,p.y)*smoothstep(0.06,-0.07,p.y);
  // Fade the scattered light first, leaving the horizon against a darkening sky.
  vec3 night = vec3(0.014,0.019,0.053) * exp(-abs(p.y)*4.2);
  night += vec3(0.095,0.024,0.011)*exp(-abs(p.y-0.058)*14.);
  night *= smoothstep(-0.08,0.032,p.y-0.4*escarpment(p.x,31.5));
  night *= smoothstep(0.,0.35,uTrack);
  fragColor = vec4(max(mix(night,col,uDay),vec3(0.)),1.0);
}
