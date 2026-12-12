// Animated silhouette creatures and plants as 2D signed distance fields.
// Conventions: local units, feet/base at y = 0, facing +x, roughly 1-2 units tall.
// `t` drives walk/swim/flap cycles. Negative distance = inside.
#include <sdf>

// ------------------------------------------------------------------ helpers
float sdLeg(vec2 p, vec2 hip, vec2 knee, vec2 foot, float r0, float r1, float r2) {
  return min(sdTaper(p, hip, knee, r0, r1), sdTaper(p, knee, foot, r1, r2));
}
vec2 rotAround(vec2 p, vec2 c, float a) { return c + rot2(a) * (p - c); }

// ------------------------------------------------------------------ Cambrian
float sdTrilobite(vec2 p, float t) {
  if (abs(p.x) > 0.8 || p.y > 0.5 || p.y < -0.1) return 1.0;
  // Segmented dome: outline ripples with the thoracic segments.
  float seg = 0.012 * sin(p.x * 60.0);
  float dome = sdEllipse(p - vec2(0.0, 0.0), vec2(0.5, 0.17 + seg));
  dome = max(dome, -p.y);
  // Genal spines trailing back and antennae forward.
  float spine = sdTaper(p, vec2(0.38, 0.03), vec2(0.62, 0.0), 0.02, 0.003);
  float ant = sdBezierTaper(p, vec2(0.46, 0.08), vec2(0.62, 0.2 + 0.03 * sin(t * 3.0)), vec2(0.75, 0.12), 0.008, 0.003);
  float tail = sdTaper(p, vec2(-0.45, 0.03), vec2(-0.58, 0.0), 0.03, 0.004);
  return min(min(dome, spine), min(ant, tail));
}

float sdAnomalocaris(vec2 p, float t) {
  if (abs(p.x) > 1.5 || abs(p.y) > 0.6) return 1.0;
  float d = sdEllipse(p, vec2(0.62, 0.1));
  // A slightly oblique view of the flaps. Waves run back from the head.
  for (int i = 0; i < 11; i++) {
    float f = float(i);
    float x = 0.51 - f * 0.096;
    float k = 1.0 - 0.49 * smoothstep(5.0, 11.0, f);
    float lift = sin(t * 4.8 - f * 0.72);
    vec2 root = vec2(x, -0.009);
    vec2 tip = vec2(-0.113 - 0.013 * lift, -k * (0.145 - 0.049 * lift));
    d = min(d, sdTaper(p, root, root + tip, 0.068*k, 0.035*k));
    d = min(d, sdTaper(p, root, root + vec2(tip.x,0.145*k + 0.033*lift), 0.056*k, 0.028*k));
  }
  d = min(d, sdEllipse(p - vec2(0.62, 0.02), vec2(0.13, 0.08)));
  // Paired compound eyes, and two flexible frontal appendages. Teeth point
  // inwards along the grasping face of each segment.
  for (int j = 0; j < 2; j++) {
    float side = float(j);
    vec2 eye = vec2(0.67-0.088*side,0.188+0.028*side);
    d = min(d, sdTaper(p, vec2(0.62, 0.07), eye, 0.019, 0.011));
    d = min(d, sdCircle(p-eye, 0.036-0.006*side));
    if (p.x < 0.54) continue;
    vec2 a = vec2(0.685, -0.013+0.045*side);
    float curl = 0.42 + 0.36 * sin(t * 2.0 + side * 0.57);
    for (int k = 0; k < 8; k++) {
      float f = float(k)/8.0;
      float ang = 0.18*side - 0.13 - f * (1.51 + curl);
      vec2 v = vec2(cos(ang),sin(ang));
      vec2 b = a + v*(0.049+0.006*side);
      d = min(d, sdTaper(p,a,b,0.035-0.023*f,0.031-0.023*f));
      d = min(d, sdTaper(p,b,b+vec2(v.y,-v.x)*(0.09-0.051*f),0.012-0.006*f,0.002));
      a = b;
    }
  }
  // Three overlapping blades of the tail fan visible on the near side.
  for(int i=0; i<3; i++) {
    float a = float(i)-1.0;
    d = min(d, sdTaper(p,vec2(-0.49,0.0),vec2(-0.872+0.058*a*a,0.129*a),0.068,0.012));
  }
  return d;
}

// Jellyfish bell + trailing tentacles (for glowing, translucent rendering use the distance smoothly).
float sdJelly(vec2 p, float t, float ph) {
  if (abs(p.x) > 0.5 || p.y > 0.35 || p.y < -1.2) return 1.0;
  float pulse = 0.5 + 0.5 * sin(t * 2.2 + ph);
  vec2 r = vec2(0.26 - 0.04 * pulse, 0.2 + 0.03 * pulse);
  float bell = max(sdEllipse(p, r), -p.y - 0.02);
  float d = bell;
  for (int i = 0; i < 5; i++) {
    float x0 = -0.18 + float(i) * 0.09;
    vec2 a = vec2(x0, 0.0);
    float len = 0.6 + 0.25 * fract(float(i) * 0.37 + ph);
    vec2 prev = a;
    for (int k = 1; k <= 5; k++) {
      float s = float(k) / 5.0;
      vec2 b = vec2(x0 + 0.05 * sin(t * 1.7 + s * 5.0 + float(i) + ph), -len * s);
      d = min(d, sdTaper(p, prev, b, 0.008, 0.005));
      prev = b;
    }
  }
  return d;
}

float sdSponge(vec2 p) {
  if (abs(p.x) > 0.5 || p.y > 1.2 || p.y < -0.1) return 1.0;
  float d = sdTaper(p, vec2(0.0, 0.0), vec2(0.03, 0.8), 0.12, 0.2);
  d = min(d, sdTaper(p, vec2(0.05, 0.0), vec2(0.28, 0.55), 0.06, 0.11));
  d = min(d, sdTaper(p, vec2(-0.05, 0.0), vec2(-0.25, 0.45), 0.05, 0.1));
  return d;
}

// Crinoid-like stalk with a feathery crown swaying in the current.
float sdCrinoid(vec2 p, float t, float ph) {
  if (abs(p.x) > 0.6 || p.y > 1.6 || p.y < -0.1) return 1.0;
  float sway = 0.12 * sin(t * 0.8 + ph);
  vec2 top = vec2(sway, 1.05);
  float d = sdBezierTaper(p, vec2(0.0, 0.0), vec2(0.0, 0.6), top, 0.02, 0.012);
  for (int i = 0; i < 7; i++) {
    float a = -1.1 + float(i) * 0.37 + 0.1 * sin(t + float(i));
    vec2 tip = top + vec2(sin(a), cos(a)) * 0.32;
    d = min(d, sdBezierTaper(p, top, top + vec2(sin(a) * 0.1, 0.18), tip, 0.012, 0.004));
  }
  return d;
}

// ------------------------------------------------------------------ onto land
float tikLift(float phase) {
  return 0.029 + 0.047 * smoothstep(-0.88, 0.62, -cos(phase));
}

// The paired fins brace below the shoulders. Keep the distal fan broad
// and tapered as it flexes, with the flexible rays trailing the wrist.
float tikFin(vec2 p, float phase, float side) {
  float t = phase + side * PI;
  float lift = 0.028 * max(cos(t),0.0);
  float reach = 0.063 * sin(t);
  vec2 shoulder = vec2(0.275 + 0.046*side, 0.154 + tikLift(phase));
  vec2 elbow = vec2(0.142 + 0.213*side + 0.4*reach, 0.083 + 0.33*tikLift(phase));
  vec2 wrist = vec2(0.197 + 0.163*side + reach, 0.041 + lift);
  float fin = sdLeg(p, shoulder, elbow, wrist, 0.054, 0.04, 0.029);
  vec2 tip = wrist + vec2(-0.166, -0.031 + 0.24*lift);
  float fan = sdTriangle(p,wrist+vec2(0.016,-0.028),tip,elbow-vec2(0.02,0.025));
  float fringe = 0.0019*sin((p.x-wrist.x)*235.0);
  return smin(fin,fan-0.009+fringe,0.016);
}

float sdTiktaalik(vec2 p, float t) {
  if (abs(p.x) > 1.2 || p.y > 0.5 || p.y < -0.1) return 1.0;
  vec2 q = p;
  q.y += (0.085 - 0.018 * sin(t + 6.0 * p.x)) * (1.0 - smoothstep(-1.0, -0.1, p.x));
  q.y -= tikLift(t)*smoothstep(-0.49,0.25,p.x);
  float body = sdBezierTaper(q,vec2(-1.02,0.09),vec2(-0.33,0.157),vec2(0.29,0.148),0.013,0.11);
  float skull = sdEllipse(rot2(0.053)*(q-vec2(0.479,0.163)),vec2(0.236,0.063));
  float brow = sdEllipse(q-vec2(0.449,0.219),vec2(0.045,0.023));
  float d = smin(body, smin(skull, brow, 0.009), 0.024);
  float rear = sdTaper(p, vec2(-0.26,0.11), vec2(-0.42-0.055*sin(t),0.024), 0.043,0.019);
  return smin(d, min(rear,min(tikFin(p,t,0.0),tikFin(p,t,1.0))),0.018);
}

// ------------------------------------------------------------------ dinosaurs
float sdSauropod(vec2 p, float t, float ph) {
  if (p.x < -1.2 || p.x > 0.9 || p.y > 1.45 || p.y < -0.05) return 1.0;
  float w = t * 1.6 + ph;
  float bob = 0.01 * sin(w * 2.0);
  vec2 q = p - vec2(0.0, bob);
  float body = sdEllipse(rot2(-0.12) * (q - vec2(0.0, 0.46)), vec2(0.42, 0.21));
  float neck = sdBezierTaper(q, vec2(0.28, 0.55), vec2(0.5, 0.8), vec2(0.6, 1.25), 0.11, 0.04);
  float head = sdEllipse(rot2(-0.25) * (q - vec2(0.67, 1.28)), vec2(0.075, 0.035));
  float tail = sdBezierTaper(q, vec2(-0.32, 0.46), vec2(-0.7, 0.42), vec2(-1.08, 0.22), 0.1, 0.012);
  float d = smin(body, neck, 0.06);
  d = min(d, head);
  d = smin(d, tail, 0.05);
  // Pillar legs, near and far pairs in opposite phase.
  for (int i = 0; i < 4; i++) {
    float fi = float(i);
    float ph2 = w + (fi < 2.0 ? 0.0 : PI) + (mod(fi, 2.0) < 1.0 ? 0.0 : PI * 0.5);
    float sw = 0.06 * sin(ph2);
    float lift = max(0.0, cos(ph2)) * 0.03;
    vec2 hip = fi < 2.0 ? vec2(0.24, 0.42) : vec2(-0.22, 0.4);
    vec2 foot = hip + vec2(sw, -hip.y + lift);
    vec2 knee = mix(hip, foot, 0.5) + vec2(fi < 2.0 ? 0.015 : -0.02, 0.0);
    d = min(d, sdLeg(q, hip, knee, foot, 0.07, 0.055, 0.05));
  }
  return d;
}

vec2 trexHead(vec2 p, float w) {
  return rot2(0.05*sin(w)) * (p - vec2(0.362,0.72+0.015*abs(sin(w))));
}

float sdTrex(vec2 p, float t, float ph) {
  if (p.x < -1.21 || p.x > 0.8 || p.y > 1.0 || p.y < -0.05) return 1.0;
  float w = t * 2.4 + ph;
  float bob = 0.015 * abs(sin(w));
  vec2 q = p - vec2(0.0, bob);
  float body = sdEllipse(rot2(0.12) * (q - vec2(0.02, 0.56)), vec2(0.3, 0.15));
  vec2 tip = vec2(-1.16,0.514 + 0.029*sin(w-1.7));
  float tail = sdBezierTaper(q, vec2(-0.19,0.59), vec2(-0.46,0.645+0.022*sin(w)), vec2(-0.72,0.564), 0.137,0.047);
  tail = smin(tail, sdBezierTaper(q,vec2(-0.72,0.564),vec2(-0.975,0.48),tip,0.047,0.005),0.008);
  float neck = sdBezierTaper(q,vec2(0.216,0.6),vec2(0.294,0.68),vec2(0.385,0.72),0.131,0.09);
  vec2 hq = trexHead(p,w);
  // Raised brow, shallow saddle and a deep, nearly vertical upper muzzle.
  float skull = sdTaper(hq,vec2(0.029,0.028),vec2(0.262,0.026),0.091,0.059);
  skull = -smin(-skull, -dot(hq-vec2(0.299,0.017),vec2(0.977,0.213)),0.041);
  float brow = sdTaper(hq,vec2(0.04,0.107),vec2(0.088,0.104),0.028,0.018);
  skull = smin(skull,brow,0.015);
  skull = smin(skull,sdTaper(hq,vec2(0.159,0.077),vec2(0.227,0.071),0.018,0.024),0.01);
  float teeth = 0.014*max(0.0,sin(hq.x * 241.0))*band(hq.x,0.128,0.273,0.022);
  skull -= teeth*(1.0-smoothstep(-0.032,0.0,hq.y));
  vec2 jawP = rot2(0.176+0.061*sin(w*0.5))*hq;
  float jaw = sdTaper(jawP,vec2(0.026,-0.044),vec2(0.266,-0.041),0.057,0.022);
  jaw = smin(jaw,sdTaper(jawP,vec2(0.187,-0.047),vec2(0.25,-0.049),0.027,0.026),0.006);
  float arm = sdLeg(q, vec2(0.26, 0.55), vec2(0.31, 0.46), vec2(0.37, 0.475), 0.028, 0.016, 0.009);
  arm = min(arm, sdTaper(q, vec2(0.365, 0.475), vec2(0.39, 0.453), 0.01, 0.002));
  float d = smin(body, tail, 0.06);
  d = smin(d, neck, 0.066);
  d = smin(d, min(skull, jaw), 0.02);
  d = min(d, arm);
  // Stride length 0.65 body units. The supporting foot travels back
  // at the speed of the ground, the other swings past on a lifted arc.
  for (int i = 0; i < 2; i++) {
    float cycle = fract(w / TAU + float(i) * 0.5);
    float swing = saturate(2.0 * cycle - 1.0);
    float reach = 0.65 * (0.25 - cycle + smoothstep(0.0, 1.0, swing));
    float lift = 0.085 * sin(PI * swing);
    vec2 hip = vec2(-0.024, 0.54 + bob);
    vec2 knee = vec2(0.082 + reach * 0.55, 0.326 + lift * 0.55);
    vec2 hock = vec2(-0.073 + reach, 0.15 + lift);
    vec2 foot = vec2(reach, 0.016 + lift);
    d = smin(d, sdTaper(p, hip, knee, 0.122, 0.066), 0.03);
    d = smin(d, sdTaper(p, knee, hock, 0.064, 0.037), 0.02);
    d = min(d, sdTaper(p, hock, foot, 0.035, 0.029));
    d = min(d, sdTaper(p, foot, foot + vec2(0.131, -0.014 - lift * 0.26), 0.032, 0.006));
  }
  return d;
}

float sdPtero(vec2 p, float t, float ph) {
  if (abs(p.x) > 1.3 || abs(p.y) > 0.8) return 1.0;
  float flap = sin(t * 3.2 + ph);
  float body = sdEllipse(p, vec2(0.16, 0.045));
  float head = sdTaper(p, vec2(0.14, 0.02), vec2(0.42, -0.02), 0.03, 0.004);
  float crest = sdTaper(p, vec2(0.14, 0.03), vec2(-0.02, 0.16), 0.02, 0.004);
  vec2 tip = vec2(-0.2, 0.55 * flap);
  float wing = sdTriangle(p, vec2(0.08, 0.02), vec2(-0.08, 0.0), vec2(-0.25 + 0.05 * flap, tip.y * 1.6));
  float wing2 = sdTriangle(p, vec2(0.06, -0.01), vec2(-0.1, -0.02), vec2(-0.3, tip.y * 1.2 - 0.1));
  return min(min(body, head), min(crest, min(wing, wing2)));
}

// ------------------------------------------------------------------ mammals and people
float sdMammal(vec2 p, float t) {
  if (abs(p.x) > 0.8 || p.y > 0.8 || p.y < -0.05) return 1.0;
  float sniff = 0.016 * sin(t * 5.0);
  float rise = 0.07 * (1.0 + sin(t * 1.05));
  vec2 skull = vec2(0.19 - 0.23 * rise, 0.255 + sniff + rise);
  float haunch = sdEllipse(p - vec2(-0.067,0.135),vec2(0.154,0.14));
  float chest = sdTaper(p, vec2(0.016,0.15), skull-vec2(0.044,0.03),0.108,0.073);
  float d = smin(haunch,chest,0.06);
  vec2 q = p-skull;
  float head = sdEllipse(q,vec2(0.104,0.085));
  head = smin(head,sdTaper(q,vec2(0.04,0),vec2(0.164,0.015+sniff),0.067,0.012),0.026);
  head = min(head,sdCircle(q-vec2(0.16,0.016+sniff),0.014));
  head = smin(head,sdEllipse(q-vec2(-0.052,0.078),vec2(0.041,0.052)),0.007);
  d = smin(d,head,0.025);
  d = min(d,sdTaper(p,vec2(-0.1,0.04),vec2(0.041,0.012),0.04,0.02));
  vec2 paw = vec2(0.18,0.038+rise);
  d = smin(d,sdTaper(p,vec2(0.088,0.135+rise),paw,0.043,0.024),0.03);
  d = min(d,sdTaper(p,paw,paw+vec2(0.061,-0.019),0.023,0.011));
  float tail = sdBezierTaper(p,vec2(-0.17,0.118),vec2(-0.39,0.0),
                              vec2(-0.585,0.23+0.052*sin(t*1.3)),0.033,0.009);
  return smin(d,tail,0.019);
}

// A person, feet at 0, ~1.0 tall. `look` tilts the head up (0 = ahead, 1 = sky).
float sdPerson(vec2 p, float look, float t) {
  if (abs(p.x) > 0.5 || p.y > 1.1 || p.y < -0.05) return 1.0;
  float breathe = 0.004 * sin(t * 1.5);
  float head = sdEllipse(rot2(0.5 * look) * (p - vec2(0.02 * look, 0.92 + breathe)), vec2(0.055, 0.068));
  float torso = sdTaper(p, vec2(0.0, 0.8), vec2(0.0, 0.5), 0.09, 0.075);
  float hips = sdEllipse(p - vec2(0.0, 0.5), vec2(0.08, 0.06));
  float legA = sdTaper(p, vec2(-0.03, 0.48), vec2(-0.05, 0.0), 0.045, 0.028);
  float legB = sdTaper(p, vec2(0.03, 0.48), vec2(0.06, 0.0), 0.045, 0.028);
  float armA = sdLeg(p, vec2(0.0, 0.78), vec2(-0.02, 0.6), vec2(0.0, 0.46), 0.03, 0.025, 0.02);
  float armB = sdLeg(p, vec2(0.02, 0.78), vec2(0.06, 0.6), vec2(0.05, 0.46), 0.03, 0.025, 0.02);
  float d = smin(torso, hips, 0.04);
  d = smin(d, head, 0.02);
  return min(d, min(min(legA, legB), min(armA, armB)));
}

// Seated person, facing +x (towards a fire), ~0.65 tall.
float sdSitter(vec2 p, float t, float ph) {
  if (abs(p.x) > 0.6 || p.y > 0.8 || p.y < -0.05) return 1.0;
  float sway = 0.01 * sin(t * 0.9 + ph);
  float head = sdCircle(p - vec2(0.05 + sway, 0.64), 0.06);
  float torso = sdTaper(p, vec2(0.02 + sway, 0.56), vec2(-0.04, 0.22), 0.08, 0.08);
  float thigh = sdTaper(p, vec2(-0.02, 0.2), vec2(0.24, 0.26), 0.07, 0.05);
  float shin = sdTaper(p, vec2(0.24, 0.26), vec2(0.28, 0.0), 0.045, 0.03);
  float arm = sdLeg(p, vec2(0.03 + sway, 0.5), vec2(0.14, 0.34), vec2(0.24, 0.3), 0.03, 0.025, 0.02);
  return min(smin(smin(torso, head, 0.02), thigh, 0.03), min(shin, arm));
}

// ------------------------------------------------------------------ plants
// The leaflets curve out at alternating angles from a bowed rib.
// Work along the chord so the spacing follows the frond as it sways.
float sdFrond(vec2 p, vec2 tip, float arch, float width, float seed) {
  float l = length(tip);
  vec2 n = tip/l;
  float t = dot(p,n)/l;
  float u = clamp(t,0.0,1.0);
  float y = dot(p,vec2(n.y,-n.x)) - arch * 4.0*u*(1.0-u);
  float d = max(abs(y)-mix(0.015,0.003,u),max(-t,t-1.0)*l);
  float span = width * sqrt(max(0.0,4.0*u*(1.0-u))) * smoothstep(0.09,0.32,u);
  float along = t - abs(y)*(0.48 + 0.69*t) + 0.017*sign(y) + seed;
  float leaf = abs(fract(along*15.0)-0.5)*l/15.0;
  return min(d,max(leaf-0.011*(1.13-saturate(abs(y)/max(span,0.001))),abs(y)-span));
}

float sdFern(vec2 p, float t, float ph, float s) {
  p /= s;
  if (abs(p.x)>1.3 || p.y>1.35 || p.y<-.08) return 1.0;
  float d=1e9;
  for(int i=0;i<7;i++) {
    float j=float(i);
    float a=-1.12+j*0.367+0.064*sin(t*1.2+ph+j);
    float len=0.61+0.47*hash11(ph*36.0+j);
    vec2 tip=vec2(sin(a),cos(a))*len;
    d=min(d,sdFrond(p,tip,-0.21*sin(a),0.092,j*0.137));
  }
  return d*s;
}

float sdCycad(vec2 p, float t, float ph, float s) {
  p/=s;
  if(abs(p.x)>1.44 || p.y>1.95 || p.y<-.1) return 1.0;
  vec2 top = vec2(0.075*sin(ph*3.0+0.21*t),0.84);
  float d = sdTaper(p,vec2(0),top,0.091,0.066)-0.006*sin(98.0*p.y+11.0*p.x);
  for(int i=0;i<11;i++) {
    float j=float(i);
    float a=-1.72+0.34*j+0.055*sin(t*0.83+ph+j);
    vec2 tip=vec2(sin(a)*1.16,cos(a)*0.88-0.13)*(0.57+0.39*hash11(2.1*j+ph));
    d=min(d,sdFrond(p-top,tip,-0.22*sin(a),0.117,j*0.171));
  }
  return d*s;
}

float sdConifer(vec2 p, float s) {
  if (abs(p.x) > 0.5 * s || p.y > 2.2 * s || p.y < -0.05) return 1.0;
  float d = sdTaper(p, vec2(0.0), vec2(0.0, 2.0 * s), 0.05 * s, 0.01 * s);
  for (int i = 0; i < 6; i++) {
    float y = (0.45 + float(i) * 0.26) * s;
    float w = (0.42 - float(i) * 0.06) * s;
    d = min(d, sdTriangle(p, vec2(-w, y), vec2(w, y), vec2(0.0, y + 0.42 * s)));
  }
  return d;
}

// Forked, leaning boughs with separate sprays of leaves at the tips.
float sdAcacia(vec2 p, float s, float seed) {
  p /= s;
  if (abs(p.x) > 1.46 || p.y > 1.64 || p.y < -0.06) return s;
  vec2 fork = vec2(0.21*sin(seed+0.5),0.51+0.12*cos(seed));
  float tree = sdBezierTaper(p,vec2(0),vec2(-fork.x*0.3,0.36),fork,0.057,0.035);
  float crown = 5.0;
  for (int i=0; i<8; i++) {
    float id = float(i);
    vec3 h = hash31(17.*id+12.44*seed);
    float x = (id-3.5)*0.229+(h.x-0.6)*0.23;
    vec2 tip = vec2(x+fork.x,1.27-0.21*x*x-0.145*h.y);
    vec2 joint = mix(fork,tip,0.47) + vec2(0.17*(h.z-0.5),0.11*(h.y-0.5));
    tree=min(tree,sdTaper(p,fork,joint,0.026,0.016));
    tree=min(tree,sdTaper(p,joint,tip,0.016,0.005));
    tree=min(tree,sdTaper(p,joint,tip+vec2(0.13,-0.023),0.01,0.004));
    crown=min(crown,sdEllipse(p-tip,vec2(0.19+0.16*h.z,0.064+0.09*h.x)));
  }
  float edge = 0.026*sin(p.x*34.+seed)*sin(p.y*19.+p.x*4.);
  return min(tree+0.004*sin(75.*p.y),crown+edge)*s;
}
float sdAcacia(vec2 p, float s) { return sdAcacia(p, s, 0.0); }

// A date palm, base at the origin, s tall: a slender trunk leaning a little, and a crown of
// arching fronds whose leaflets fray their edges. t and ph sway it in the wind.
float sdDatePalm(vec2 p, float t, float ph, float s) {
  if (abs(p.x) > 0.75 * s || p.y > 1.35 * s || p.y < -0.05 * s) return 1.0;
  float sway = 0.02 * s * sin(t * 0.9 + ph);
  vec2 top = vec2(0.07 * s + sway, s);
  float d = sdBezierTaper(p, vec2(0.0), vec2(-0.02 * s, 0.55 * s), top, 0.034 * s, 0.024 * s);
  for (int i = 0; i < 12; i++) {
    float fi = float(i);
    float a = -2.5 + fi * (5.0 / 11.0) + 0.06 * sin(t * 1.3 + fi + ph);
    vec2 dir = vec2(sin(a), cos(a));
    float len = (0.36 + 0.1 * fract(fi * 0.618 + ph)) * s;
    vec2 tip = top + dir * len + vec2(0.0, -len * 0.55 * abs(dir.x) - (dir.y < 0.0 ? 0.1 * s : 0.0));
    vec2 ctrl = top + dir * len * 0.55 + vec2(0.0, 0.1 * s * (1.0 - abs(dir.x) * 0.3));
    float f = sdBezierTaper(p, top, ctrl, tip, 0.02 * s, 0.003 * s);
    // Leaflets: the frond's edge breaks up into fine points.
    f -= 0.012 * s * smoothstep(0.03 * s, 0.0, f) * (0.5 + 0.5 * sin(dot(p - top, vec2(dir.y, -dir.x)) * 0.0 + length(p - top) / s * 90.0));
    d = min(d, f);
  }
  // Clusters of dates under the crown.
  d = min(d, sdEllipse(p - top - vec2(0.03 * s, -0.06 * s), vec2(0.03, 0.045) * s));
  return d;
}

// An Italian cypress, base at the origin, s tall: a narrow flame of dark foliage.
float sdCypress(vec2 p, float s) {
  if (abs(p.x) > 0.15 * s || p.y > 1.05 * s || p.y < -0.02 * s) return 1.0;
  float d = sdTaper(p, vec2(0.0, 0.34 * s), vec2(0.0, s), 0.075 * s, 0.003 * s);
  d = smin(d, sdTaper(p, vec2(0.0, 0.02 * s), vec2(0.0, 0.34 * s), 0.045 * s, 0.075 * s), 0.02 * s);
  return d + 0.006 * s * gnoise(p * 60.0 / s);
}
