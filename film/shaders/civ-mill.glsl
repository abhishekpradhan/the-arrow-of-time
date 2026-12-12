// Industry, c. 1850: dusk over a mill town. The sky burns red behind a forest of chimneys, their
// smoke rolling off into a brown pall lit from below; the mills' windows are lit for the late
// shift. A steam train crosses the brick viaduct, overtaking us, its firebox lighting the plume
// that rolls back over the carriages. On the canal below, a horse still tows a narrowboat along
// the towpath: the old way beside the new.
#include <arrow-of-time/civ-common>

const float HY = -0.075;
const vec3 INK = vec3(0.018, 0.011, 0.012);
const vec3 LAMP = vec3(1.0, 0.58, 0.24);
const vec3 FURNACE = vec3(1.0, 0.36, 0.1);

// The train's position along the viaduct (layer coordinates): it runs right, faster than we do.
float trainX() { return -0.55 + 0.32 * (uT + 0.6); }

// Wheels roll by the distance travelled along the rail. The crank pin
// drives the connecting rod, whose far end is held on a horizontal guide.
float wheel(vec2 p, float r, float travel) {
  float len = length(p);
  if (len>r+0.012) return len-r;
  float theta = atan(p.y,p.x+1e-7)+travel/r;
  float spokes = abs(sin(7.*theta))*len/7.;
  return min(min(abs(len-r+0.008)-0.009, len-0.022), max(spokes-0.0049,len-r));
}

vec3 train(vec3 bg, vec2 r) {
  float aa = PX/0.13;
  float run = trainX()/0.13;
  float phase = run/0.134;
  vec2 pin = vec2(0.058,0.134)+vec2(cos(phase),-sin(phase))*0.079;
  vec2 rod = vec2(pin.x+sqrt(0.086-pow(abs(pin.y-0.13),2.)),0.13);
  float d = sdBox(r-vec2(0.,0.235),vec2(0.532,0.020));
  d=min(d,sdBox(r-vec2(-1.7,0.131),vec2(1.92,0.011)));
  d=min(d,wheel(r-vec2(0.058,0.134),0.134,run));
  d=min(d,wheel(r-vec2(0.39,0.081),0.081,run));
  d=min(d,wheel(r-vec2(-0.32,0.089),0.089,run));
  d=min(d,sdBox(r-vec2(0.394,0.154),vec2(0.104,0.039)));
  float boiler=sdRoundBox(r-vec2(0.099,0.329),vec2(0.339,0.098),0.042);
  d=min(d,boiler);
  d=min(d,sdRoundBox(r-vec2(-0.242,0.338),vec2(0.088,0.134),0.026));
  d=min(d,sdRoundBox(r-vec2(0.011,0.421),vec2(0.05,0.078),0.049));
  d=min(d,sdTaper(r,vec2(0.384,0.408),vec2(0.384,0.648),0.039,0.032));
  d=min(d,sdBox(r-vec2(0.384,0.646),vec2(0.052,0.017)));
  d=min(d,sdBox(r-vec2(0.384,0.624),vec2(0.043,0.018)));
  d=min(d,sdBox(r-vec2(-0.122,0.46),vec2(0.011,0.052)));
  d=min(d,sdBox(r-vec2(-0.122,0.501),vec2(0.034,0.009)));
  d=min(d,sdCircle(r-vec2(0.482,0.304),0.029));
  d=min(d,sdSegment(r,vec2(0.47,0.223),vec2(0.47,0.308))-0.012);
  // Driver at the open footplate, passenger compartment and uneven coal.
  d=min(d,sdTaper(r,vec2(-0.426,0.24),vec2(-0.39,0.446),0.052,0.032));
  d=min(d,sdCircle(r-vec2(-0.385,0.492),0.039));
  d=min(d,sdBox(r-vec2(-0.38,0.521),vec2(0.056,0.009)));
  d=min(d,sdSegment(r,vec2(-0.411,0.434),vec2(-0.302,0.366))-0.018);
  d=min(d,sdBox(r-vec2(-0.723,0.193),vec2(0.193,0.062)));
  d=min(d,sdEllipse(r-vec2(-0.737,0.253),vec2(0.182,0.062))+0.013*gnoise(r*82.));
  for(int i=0;i<2;i++) d=min(d,wheel(r-vec2(-0.839+float(i)*0.234,0.074),0.074,run));
  float k=clamp(floor((-r.x-0.952)/0.754),0.,2.);
  vec2 v=r+vec2(1.329+k*0.754,0.);
  float roof=0.422-0.167*v.x*v.x;
  float coach=sdRoundBox(v-vec2(0.,0.264),vec2(0.336,0.139),0.018);
  coach=min(coach, max(abs(v.y-roof)-0.018,abs(v.x)-0.356));
  coach=min(coach,sdBox(v-vec2(0.,0.126),vec2(0.35,0.019)));
  for(int i=0;i<2;i++) coach=min(coach,wheel(v-vec2(-0.224+float(i)*0.448,0.071),0.071,run));
  float panel=floor(v.x/0.103+3.);
  float ux=mod(v.x,0.103)-0.0515;
  float pane = sdRoundBox(vec2(ux,v.y-0.321),vec2(0.038,0.051),0.011);
  float shade = hash12(vec2(panel,k));
  float win = cover(max(pane,abs(v.x)-0.308),aa)*(0.27+0.79*shade);
  win *= 1.0-0.82*cover(sdCircle(vec2(ux-0.008,v.y-0.292),0.021),aa)*step(0.28,shade);
  win *= 1.0-0.76*cover(abs(v.y-0.341)-0.004,aa);
  vec3 paint=INK*0.42;
  if(coach<d) paint+=LAMP*win+vec3(0.093,0.034,0.012)*cover(sdBox(vec2(ux,v.y-0.205),vec2(0.045,0.043)),aa);
  float brass=max(abs(mod(r.x+0.014,0.152)-0.076)-0.006,boiler);
  paint+=LAMP*(0.26*cover(brass,aa)+0.19*cover(max(boiler,abs(r.y-0.389)-0.009),aa));
  vec3 col=mix(bg,paint,cover(min(d,coach),aa));
  col=mix(col,vec3(0.19,0.12,0.094),cover(sdSegment(r,pin,rod)-0.012,aa));
  col+=LAMP*2.5*exp(-length(r-vec2(0.492,0.304))*29.);
  col+=FURNACE*1.62*exp(-length(r-vec2(-0.328,0.291))*13.);
  return col;
}

vec3 scene(vec2 p) {
  float e = uElev;
  SkyTone st = skyTone(e);
  vec3 col = paintSky(p, HY, uSun, e);
  vec4 c1 = stratus(p, uSun, e, HY, 0.1, 0.06, 0.6, uGTime, 11.0);
  col = col * (1.0 - c1.a) + c1.rgb;
  col += nightStars(p, PX, uGTime, 13.0, st.stars * smoothstep(0.1, 0.3, p.y - HY));

  // ---- far: the moors, dark against the afterglow.
  vec2 q = L(p, 0.1);
  vec3 air = airAt(q.x, HY, uSun, e);
  float moor = HY + 0.012 + 0.018 * fbm(vec2(q.x * 1.4 + 9.0, 1.0), 4);
  fill(col, q.y - moor, PX, inkIn(air, 0.55, INK));

  // ---- the mill town: long mills with rows of lit windows, a forest of chimneys, the smoke.
  q = L(p, 0.28);
  air = airAt(q.x, HY, uSun, e);
  float cw = 0.14;
  float c0 = floor(q.x / cw);
  float town = q.y - (HY - 0.01);
  float lit = 0.0;
  for (int j = -1; j <= 1; j++) {
    float c = c0 + float(j);
    vec4 h = hash42(vec2(c, 51.0));
    float x = (c + 0.5) * cw + (h.x - 0.5) * 0.04;
    float mw = cw * (0.3 + 0.12 * h.y), mh = 0.06 + 0.05 * h.z;
    float mill = sdBox(q - vec2(x, HY - 0.01 + mh * 0.5), vec2(mw, mh * 0.5));
    // A slate roof, cornice, an occasional water tank, and chimney caps.
    float topY=HY-0.01+mh;
    mill=min(mill,sdTriangle(q,vec2(x-mw-0.003,topY),vec2(x+mw+0.003,topY),vec2(x-0.16*mw,topY+0.015*h.x)));
    mill=min(mill,sdBox(q-vec2(x,topY),vec2(mw+0.0025,0.0014)));
    if(h.x<0.5) mill=min(mill,sdBox(q-vec2(x-mw*0.49,topY+0.003),vec2(0.009,0.013)));
    mill=min(mill,sdBox(q-vec2(x+mw*0.7,HY+mh+0.07+0.06*h.w),vec2(0.0076,0.0025)));
    // Rows of tall windows, most of them lit.
    vec2 wq = vec2((q.x - x + mw) / 0.011, (q.y - HY + 0.01) / 0.012);
    vec2 f = fract(wq);
    float w = cover(sdRoundBox(f-0.5,vec2(0.166,0.29),0.086),PX/0.011)*pow(hash12(floor(wq)+c),2.)*1.33;
    if (mill < 0.0) lit = max(lit, w * step(0.6, wq.x) * step(wq.x, mw * 2.0 / 0.011 - 0.5) * step(q.y, HY - 0.01 + mh - 0.004));
    float chim = sdTaper(q, vec2(x + mw * 0.7, HY - 0.01), vec2(x + mw * 0.7, HY + mh + 0.07 + 0.06 * h.w), 0.008, 0.0055);
    float chim2 = h.x > 0.5 ? sdTaper(q, vec2(x - mw * 0.4, HY - 0.01), vec2(x - mw * 0.4, HY + mh + 0.04 + 0.04 * h.x), 0.007, 0.005) : 1e9;
    town = min(town, min(mill, min(chim, chim2)));
  }
  col = mix(col, inkIn(air, 0.3, INK) + LAMP * lit * 1.3, cover(town, PX));
  // Smoke from the chimneys: billowing columns that bend away east and spread into a brown pall,
  // lit from below by the furnaces and the afterglow.
  float smoke = 0.0, hot = 0.0;
  for (int j = -1; j <= 2; j++) {
    float c = c0 + float(j);
    vec4 h = hash42(vec2(c, 51.0));
    float x = (c + 0.5) * cw + (h.x - 0.5) * 0.04;
    float mw = cw * (0.3 + 0.12 * h.y), mh = 0.06 + 0.05 * h.z;
    vec2 top = vec2(x + mw * 0.7, HY + mh + 0.07 + 0.06 * h.w);
    vec2 r = q - top;
    float rise = r.y;
    if (rise < -0.005 || rise > 0.3) continue;
    // The column leans more the higher it gets (the wind above the roofs).
    float cx = 0.35 * rise + 1.2 * rise * rise + 0.01 * sin(rise * 30.0 - uGTime * 2.0 + c);
    float w = 0.006 + 0.1 * rise;
    float xx = (r.x - cx) / w;
    float n = fbm(vec2(q.x * 22.0 - uGTime * 0.5, q.y * 22.0 - uGTime * 0.9) + c * 3.0, 5);
    float dens = exp(-xx * xx * 1.6) * (0.55 + 0.9 * n) * smoothstep(-0.005, 0.01, rise) * exp(-rise * 5.0);
    smoke = max(smoke, saturate(dens));
    hot = max(hot, saturate(dens) * exp(-rise * 25.0));
  }
  float pall = smoothstep(HY + 0.1, HY + 0.2, q.y) * smoothstep(HY + 0.36, HY + 0.22, q.y) * smoothstep(0.35, 0.72, fbm(q * vec2(3.0, 10.0) + vec2(-uGTime * 0.03, 0.0), 5));
  smoke = max(smoke, pall * 0.55);
  vec3 smc = mix(vec3(0.2, 0.1, 0.09), vec3(0.09, 0.06, 0.08), smoothstep(HY, HY + 0.3, q.y)) + FURNACE * 0.35 * hot + st.glow * 0.12 * smoothstep(0.5, 0.0, abs(q.x - uSun.x));
  col = mix(col, smc, smoke * 0.8);

  // ---- the viaduct and the train crossing it.
  q = L(p, 0.62);
  air = airAt(q.x, HY, uSun, e);
  float deck = -0.05;
  float arches;
  {
    float id = floor(q.x / 0.14 + 0.5);
    float ax = q.x - id * 0.14;
    float opening = max(length(vec2(ax, max(q.y - (deck - 0.055), 0.0))) - 0.048, -(q.y + 0.2));
    arches = max(max(q.y - deck, -0.2 - q.y), -opening);
    arches = min(arches, sdBox(q - vec2(0.0, deck + 0.008), vec2(3.0, 0.008)));
  }
  vec3 brick = inkIn(air, 0.1, INK) + FURNACE * 0.03;
  vec2 joints = q * vec2(92,220);
  joints.x += 0.5 * mod(floor(joints.y), 2.);
  brick *= 0.72 + 0.31 * hash12(floor(joints)) + 0.11 * gnoise(q * 240.);
  col = mix(col, brick, cover(arches, PX));
  float rail=min(abs(q.y-deck-0.029)-0.00085,max(abs(fract(52.*q.x)-0.5)*0.0192-0.00083,q.y-deck-0.029));
  fill(col,max(rail,deck+0.015-q.y),PX,INK);
  float tx = trainX();
  col = train(col,(q - vec2(tx,deck+0.016))/0.13);
  // The plume: steam and smoke rolling back from the chimney over the train, lit by the
  // firebox from below, sparks flying.
  vec2 ch = vec2(tx + 0.052, deck + 0.016 + 0.087);
  vec2 rel = q - ch;
  float along = -rel.x;
  if (along > -0.02) {
    float rise = 0.08 * sqrt(max(along, 0.0)) + 0.04 * along;
    float w = 0.016 + 0.117 * sqrt(max(along, 0.0));
    float y = (rel.y - rise) / w;
    float n = fbm(vec2(q.x * 30.0 + uGTime * 3.0, q.y * 30.0), 4);
    y += (0.25+0.55*max(along,0.))*gfbm(q*28.+vec2(uT*1.2,-uT*1.9),4);
    float dens = exp(-y * y * 1.3) * smoothstep(-0.02, 0.01, along) * exp(-along * 1.1) * (0.6 + 0.9 * n);
    vec3 pc = mix(vec3(0.35, 0.3, 0.32), vec3(0.1, 0.08, 0.1), smoothstep(-0.5, 1.0, y));
    pc += FURNACE * 0.9 * exp(-along * 6.0) * smoothstep(0.5, -1.0, y);
    col = mix(col, pc, saturate(dens * 1.4) * 0.85);
  }
  for (int i = 0; i < 18; i++) {
    float fi = float(i);
    vec3 h = hash31(fi * 4.3 + 7.0);
    float age = fract(uGTime * (0.8 + 0.4 * h.x) + h.y);
    vec2 sp = ch + vec2(-0.35 * age - 0.05 * h.z, 0.12 * age - 0.18 * age * age + 0.02 * h.x);
    col += FURNACE * exp(-length(q - sp) / (PX * 1.2)) * (1.0 - age) * 2.0;
  }

  // ---- the canal: a strip of dusk sky, a narrowboat towed by a horse on the towpath.
  q = L(p, 1.0);
  air = airAt(q.x, HY, uSun, e);
  float bankTop = -0.21, water = -0.225;
  fill(col, q.y - bankTop, PX, INK * 1.3);
  if (q.y < water && q.y > -0.29) {
    vec2 m = vec2(p.x + 0.003 * gnoise(vec2(q.x * 30.0, uGTime)), 2.0 * water - p.y + 0.12);
    col = mix(col, paintSky(m, HY, uSun, e) * 0.45, 1.0);
  }
  fill(col, q.y + 0.29, PX, INK);
  {
    float bx = -0.3 + 0.05 * uT;
    float boat = sdBox(q - vec2(bx, water + 0.004), vec2(0.13, 0.01));
    boat = min(boat, sdBox(q - vec2(bx - 0.06, water + 0.02), vec2(0.04, 0.012)));
    float hs = 0.089;
    vec2 hb = vec2(bx + 0.42, bankTop);
    float horse = sdHorse((q - hb) / hs, uGTime * 4.0) * hs;
    float rope = sdSegment(q, vec2(bx + 0.1, water + 0.03), hb + vec2(0.0, 0.08)) - 0.0008;
    Pose f = walkPose(uGTime * 4.0 + 2.0, 0.15);
    float man = sdFigure((q - hb - vec2(0.12, 0.0)) / 0.13, f, vec4(0.0, 0.0, 0.0, 1.0), 1.0) * 0.13;
    float lead = sdSegment(q,hb+vec2(0.068,0.103),hb+vec2(0.125,0.071))-0.0008;
    vec2 bridle = (q-hb)/hs;
    float harness = min(abs(bridle.x-0.17+0.24*(bridle.y-0.74)),abs(bridle.x+0.3));
    vec3 hide = INK*(0.65+0.55*exp(-abs(bridle.y-0.89)*12.));
    hide+=vec3(0.066,0.036,0.021)*cover(harness-0.016,PX/hs)*smoothstep(0.55,0.71,bridle.y);
    fill(col,horse,PX,hide);
    fill(col,min(min(boat,lead),min(rope,man)),PX,INK*0.79);
  }
  // ---- close by: a gas lamp, newly lit.
  q = L(p, 2.2);
  vec2 lampAt = vec2(-0.75, 0.06);
  float post = sdTaper(q, vec2(-0.75, -0.5), lampAt, 0.012, 0.007);
  float head = sdTriangle(q, lampAt + vec2(-0.03, 0.0), lampAt + vec2(0.03, 0.0), lampAt + vec2(0.0, 0.05));
  col = mix(col, INK * 0.6, soft(min(post, head), 3.0));
  col = mix(col, LAMP * 3.0, soft(sdBox(q - lampAt - vec2(0.0, 0.015), vec2(0.018, 0.014)), 2.0));
  col += LAMP * 0.35 * exp(-length(q - lampAt - vec2(0.0, 0.015)) / 0.06);
  // Light leaking through the smoke and mist above the canal.
  float haze = gfbm(vec2(p.x * 5.0 - uT*0.29, p.y * 24.0), 4);
  col += vec3(0.4,0.135,0.052)*max(0.0,0.085+0.094*haze)*exp(-abs(p.y+0.13)*16.);
  col += vec3(1.,0.43,0.12)*0.12*exp(-length(L(p,0.62)-vec2(trainX(),0.02))*14.);
  return col;
}
