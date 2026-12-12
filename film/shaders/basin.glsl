// A view from the swell and, aeons later, from the salt left on the bed.
// The same headlands frame the two bodies of light in the sky.
#include <noise>
in vec2 vUv;
out vec4 fragColor;
uniform float uAspect, uTime, uProg, uDry, uLightning, uRain;
uniform vec2 uRes;

float square(float a) { return a * a; }
const vec3 ice = vec3(0.41, 0.73, 1.0);
const vec3 peach = vec3(1.0, 0.53, 0.24);
const vec3 dark = vec3(0.008,0.022,0.031);

vec3 clouds(vec2 p, vec2 orb) {
  vec2 q = p * vec2(2.3, 4.7) + vec2(uTime * 0.034, 5.7);
  float roll = gfbm(q + 2.3, 5);
  float m = gfbm(q * 1.94 + roll, 6);
  float n = gfbm(q * 5.1 + m * 0.7, 5);
  float turbulent = m + 0.66 * roll + 0.4 * n;
  float density = smoothstep(-0.21, 0.49, turbulent + p.y * 0.98 - 0.11);
  float r = length(p - orb);
  float clear = smoothstep(0.07, 0.3, r);
  float under = exp(-abs(p.y - 0.058 - 0.07 * roll) * 11.0);
  vec3 c = mix(vec3(0.27,0.41,0.49), vec3(0.012,0.033,0.060), smoothstep(-0.17,0.43,p.y));
  c += vec3(1.0,0.61,0.35) * under * 0.33 * exp(-abs(p.x - orb.x) * 3.0);
  // The moon's sunlit edge just catches the light through the storm.
  float radius = 0.103;
  vec2 uv = (p - orb) / radius;
  float z = sqrt(max(0.0, 1.0 - dot(uv, uv)));
  vec3 normal = vec3(uv, z);
  vec3 rock = normal + 0.07 * gfbm(normal * 8.0, 4);
  // Before the great mare basalts. A young, still warm highland crust.
  float highlands = gfbm(rock * 7.1, 5);
  float detail = gfbm(rock * 29.0, 4);
  float albedo = 0.65 + 0.46 * highlands + 0.36 * detail;
  float lit = max(0.0, dot(normal, normalize(vec3(-0.88,0.43,0.17))));
  vec3 face = vec3(0.08,0.12,0.16) + vec3(1.0,0.84,0.57) * lit * albedo * 2.6;
  c = mix(c, face, (1.0 - smoothstep(radius-0.001, radius+0.001,r)) * 0.93);
  c += peach * 0.29 * exp(-r * 3.5);
  vec3 storm = vec3(0.024,0.059,0.085) * (0.86 + 0.54 * n);
  storm += under * vec3(0.25,0.28,0.29) * (1.0 - 0.9 * density);
  storm += peach * (1.0 - density) * exp(-abs(r-radius)*9.0) * 0.5;
  density *= 0.58 + 0.42 * clear;
  c = mix(c, storm, density);
  float bolt = exp(-length((p - vec2(-0.33,0.18)) * vec2(1.0,1.4)) * 6.3);
  c += ice * uLightning * bolt * (2.5 - density + 1.9 * n);
  if (uLightning > 0.001) {
    float dx = p.x + 0.34 - p.y * 0.21 + 0.061 * gfbm(vec2(p.y * 18.0,0.53),7);
    c += ice * uLightning * (2.7 * exp(-abs(dx) * 930.0) + 0.64 * exp(-abs(dx) * 120.0))
          * (1.0 - smoothstep(0.04,0.20,p.y));
  }
  if (uDry > 0.0) {
    float gauze = gfbm(q * vec2(0.6,1.55) + 0.37 * n, 5);
    vec3 dust = mix(vec3(1.0,0.59,0.22), vec3(0.54,0.18,0.069), smoothstep(0.02,0.41,p.y));
    dust *= 0.68 + 0.34 * gauze;
    dust += vec3(1,0.75,0.42) * (0.12 / (r + 0.023) + 0.33 * under);
    dust += vec3(1,0.91,0.7) * 6.0 * (1.0-smoothstep(0.089,0.092,r));
    c = dust * (0.92 + gauze*0.14);
  }
  return c;
}

// A directional spectrum. Phase speeds follow deep-water dispersion.
// Return the height and two partial derivatives for the reflection.
vec3 waves(vec2 p, float time, int count, float footprint) {
  vec2 dir = vec2(0.35,0.93675);
  float k = 0.68, a = 0.268;
  vec3 w = vec3(0);
  for(int i=0; i<13; i++) {
    if (i>=count) break;
    float phase = k * dot(p, dir) + sqrt(9.81*k) * time + 29.19*float(i);
    float amp = a / (1.0 + square(footprint*k));
    float s = sin(phase), c = cos(phase);
    w += amp * vec3(s - 0.16*c*c, dir * k * c * (1.0+0.32*s));
    dir = rot2(2.322) * dir;
    a *= 0.58;
    k *= 1.78;
  }
  return w;
}

void main() {
  vec2 p = centered(vUv, uAspect);
  float px = 1.0/uRes.y;
  float t = uTime;
  float horizon = -0.045 + 0.048*uProg;
  p.y -= horizon + 0.006*sin(t*1.35)*(1.0-uDry);
  p.x += 0.046*(uProg-0.5);
  if (uDry>0.0) {
    float heat = gfbm(p*vec2(45,110) + vec2(-t*1.2,t*3.3),3);
    p.y += 0.008 * heat * exp(-abs(p.y)*12.0);
  }
  vec2 orb = vec2(0.238, 0.142 + 0.036*uProg);
  vec3 sky = clouds(p, orb);
  vec3 fog = mix(vec3(0.24,0.32,0.35),vec3(1.25,0.58,0.23),uDry);
  vec3 basalt = mix(dark,vec3(0.12,0.047,0.023),uDry);
  vec3 col = sky;
  // Ragged curtains of rock, separated by drifting spray.
  for (int j=0; j<4; j++) {
    float i=float(j);
    float x = p.x + (uProg-0.5)*0.027*i*i;
    float side = 1.0 - smoothstep(0.01,0.37,abs(x+0.49+i*0.095));
    side += smoothstep(0.35+i*0.095,0.74+i*0.07,x);
    float broken = gfbm(vec2(x*6.0,i*9.0+6.7),7);
    float h = (0.049+0.16*side)*(0.83+broken+0.47*gfbm(vec2(29.0*x,i),5))-0.022*i;
    float foot = -i*i*0.007;
    float level = max(p.y-h,foot-p.y);
    float slope = gfbm(p * vec2(16.0,7.3)+broken*0.35+i,5);
    vec3 stone = basalt*(1.16+1.4*slope) + fog*(0.59-0.186*i);
    col = mix(col,stone,1.0-smoothstep(-px,px,level));
    col += fog * exp(-abs(p.y-foot-0.016*broken)*76.) * (0.29+0.11*slope);
  }
  if(p.y<0.0) {
    float dep = -p.y;
    vec3 rd = normalize(vec3(p,1.14));
    float l = -(1.28+0.12*sin(1.64*t))/rd.y;
    vec2 camera = vec2(0.0, 0.9*t);
    vec2 pos = camera + rd.xz*l;
    float dx = p.x-orb.x;
    if (uDry < 0.5) {
      // Bracket the first big swell and resolve the shorter waves at the hit.
      float z = l * 0.57;
      for(int i=0;i<15;i++){
        float gap = (z-l)*rd.y - waves(camera+rd.xz*z,t,5,z*px).x;
        if(gap<0.003) break;
        z += max(0.001,gap/(0.32-rd.y));
      }
      pos = camera+rd.xz*z;
      vec3 w = waves(pos, t, 13, z*px*1.4);
      vec3 n = normalize(vec3(-w.y,1.0,-w.z));
      vec3 ref = reflect(rd,n);
      float graz = pow(1.0 - saturate(-dot(n,rd)),4.0);
      float path = abs(ref.x - 0.212);
      float silver = exp(-square(path*6.7)-square((ref.y-0.16)*4.2));
      float hiss = gfbm(pos*2.7+vec2(0.0,t*1.4),4);
      vec3 sea = mix(vec3(0.009,0.033,0.048),vec3(0.022,0.125,0.144),smoothstep(-0.19,0.33,w.x));
      sea += (ice*0.21 + vec3(1.0,0.82,0.57)*silver*1.55) * (0.08+0.92*graz) * smoothstep(-0.18,0.08,ref.y);
      sea += ice*(0.32+0.49*graz)*smoothstep(0.29,0.54,w.x+hiss*0.22);
      sea += ice*uLightning*exp(-square((ref.x+0.28)*4.0))*graz;
      col = mix(col,sea,smoothstep(0.003,0.082,dep+0.017*hiss));
    } else {
      vec2 q = pos + 0.29*gfbm(pos*0.64,4);
      float crack = voronoiEdge(q * 0.83).x;
      float crust = exp(-crack*38.0) + 0.34*exp(-crack*12.0);
      float relief = gfbm(q*4.0,5);
      float seam = crust * smoothstep(0.03,0.23,dep);
      float dry = smoothstep(-0.13,0.65,dep + uProg*0.81 - 0.38 + relief*0.15);
      vec3 clay = vec3(0.76,0.37,0.145) * (0.55+0.51*relief-0.29*seam);
      clay *= 1.0+0.31*clamp(dFdy(seam)/(px*220.0),-1.0,1.0);
      vec3 pool = peach * (0.48 + 0.14*relief) + vec3(1,0.74,0.39)*1.58*exp(-square((dx+relief*0.1)*7.0));
      col = mix(col,mix(pool,clay,dry),smoothstep(0.0,0.062,dep));
    }
  }
  if (uDry < 0.5) {
    // Wind drives rain across the lens in three layers.
    for (int j=0;j<3;j++) {
      float i=float(j);
      vec2 q = vec2(p.x - 0.34*p.y,p.y+t*(1.85+i*0.38));
      q *= vec2(165.-47.*i,26.-8.*i);
      vec3 drop = hash32(floor(q));
      vec2 f = fract(q)-0.5;
      float v = exp(-square((f.x+0.6*(drop.x-0.5))*9.0)-square(f.y*5.7));
      col += uRain * ice * v * (0.02+0.026*i) * smoothstep(0.68,0.95,drop.y);
    }
  }
  fragColor=vec4(max(col,0.),1);
}
