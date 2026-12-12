// Athens, c. 400 BCE. Sunlight catches the roofs and the hills beyond.
// High on the Acropolis a Doric temple takes the light on its
// columns, cypresses and olives on the rock below it. On a terrace above the town, men in
// himations talk: one speaks, one leans on his staff and listens, one sits on the step. They are
// dark against the golden haze, edged with gold.
#include <arrow-of-time/civ-common>

const float HY = -0.03;
const vec3 INK = vec3(0.03, 0.018, 0.014);
const vec3 MARBLE = vec3(0.92, 0.84, 0.72);
uniform sampler2D uCity;

vec3 sunLight() { return vec3(1.0, 0.66, 0.34) * 2.2; }
vec3 skyLight() { return vec3(0.16, 0.15, 0.24); }

vec3 scene(vec2 p) {
  float e = uElev;
  SkyTone st = skyTone(e);
  vec3 col = paintSky(p, HY, uSun, e);
  vec4 c1 = stratus(p, uSun, e, HY, 0.2, 0.08, 0.5, uGTime, 6.0);
  col = col * (1.0 - c1.a) + c1.rgb;
  vec4 c2 = stratus(p, uSun, e, HY, 0.07, 0.03, 0.35, uGTime, 9.0);
  col = col * (1.0 - c2.a) + c2.rgb;
  col += sunDisc(p, uSun, 0.03, e);
  vec3 SL = sunLight(), SK = skyLight();

  vec2 q = L(p,0.05);
  vec3 air = airAt(q.x,HY,uSun,e);
  // The Acropolis rises inland. Three receding ridges replace the old
  // waterline, with the city nestled in front of the rock.
  for (int i=0; i<3; i++) {
    float k = float(i);
    vec2 a = L(p,0.07+0.065*k);
    float ridge = 0.04 - 0.053*k + 0.105*gfbm(vec2(a.x*3.4,k*7.0),5)
                + 0.044*cos(7.0*a.x+3.6*k);
    float dust = exp(-abs(p.x-uSun.x)*3.3);
    fill(col, p.y-ridge, PX+0.002, inkIn(air,0.48-0.126*k+0.21*dust,INK));
  }

  // Grazing light and contact shadows are baked in Cycles. The mist
  // between the hill and the terrace drifts independently of the town.
  q = L(p,0.39);
  vec4 town = texture(uCity,vec2(0.5+q.x*0.5,0.5-q.y*1.5));
  float sunMist = exp(-4.1*length(p-uSun));
  float mist = exp(-abs(q.y+0.082+0.02*gfbm(q*4.2,3))*9.);
  vec3 buildings = town.rgb*vec3(1.34,0.87,0.72)*(1.0+0.084*gnoise(q*356.));
  col = mix(col,mix(buildings,air,0.052+0.15*mist+0.34*sunMist),town.a);
  for (int i=0; i<16; i++) {
    vec3 h=hash31(float(i)+2.3);
    vec2 a=L(p,0.64+0.17*h.z)-vec2(-0.86+0.115*float(i)+0.12*h.x,-0.267);
    float d=sdCypress(a,0.095+0.088*h.y)+0.0028*gnoise(a*240.0);
    fill(col,d,PX,inkIn(air,0.018+0.056*h.x,INK));
  }
  col += air*(0.006+0.101*sunMist+0.031*mist);

  // Marble terrace with a conversation in the foreground.
  q = L(p, 1.0);
  air = airAt(q.x, HY, uSun, e);
  float terr = -0.235 + 0.003 * sin(q.x * 3.0);
  vec3 stone = MARBLE * (SK * 0.55 + SL * 0.06) * (0.9 + 0.15 * fbm(q * vec2(8.0, 40.0), 3));
  // The step's lit front edge.
  stone = mix(stone, MARBLE * (SK + SL * 0.55), smoothstep(-0.008, -0.002, q.y - terr) * smoothstep(0.0, -0.002, q.y - terr));
  fill(col, q.y - terr, PX, stone);
  // The three figures cast broken shadows across the edge of the marble.
  if (q.y < terr) {
    float z = terr - q.y;
    float dx = q.x + z * 2.9;
    float sep = min(abs(dx+0.02),min(abs(dx-0.27),abs(dx-0.41)));
    col *= 0.38 + 0.62 * smoothstep(0.003,0.035+z*0.8,sep);
  }
  float men = 1e9;
  // Variation in the edges of the heavy folded wool, fixed to the figures.
  float hem = gfbm(q*vec2(126.0,49.),3);
  q.x += 0.0026*hem;
  {
    float s = 0.21;
    vec2 b0 = vec2(-0.02, terr);
    Pose f0 = oratePose(uGTime);
    f0.handN = f0.neck + vec2(0.27, 0.025 + 0.065 * (0.5 + 0.5 * sin(uGTime * 2.1)));
    men = min(men, sdFigure((q - b0) / s, f0, vec4(1.0, 0.0, 0.0, 0.0), 1.05) * s);
    vec2 b1 = vec2(0.27, terr);
    vec2 r1 = (q - b1) / s;
    r1.x = -r1.x;
    Pose f1 = standPose(sin(uGTime * 1.2), -0.05);
    f1.handN = f1.neck + vec2(0.16, -0.12);
    men = min(men, sdFigure(r1, f1, vec4(1.0, 0.0, 0.0, 0.0), 1.05) * s);
    men = min(men, sdSegment(q, b1 + vec2(-0.16 * s, 0.0), b1 + vec2(-0.2 * s, 0.9 * s)) - 0.0018);
    vec2 b2 = vec2(0.41, terr - 0.004);
    vec2 r2 = (q - b2) / s;
    r2.x = -r2.x;
    Pose f2 = sitPose(sin(uGTime), 0.0, 0.1);
    f2.hip = vec2(0.0, 0.2);
    f2.footN = vec2(0.2, -0.0);
    f2.footF = vec2(0.16, 0.0);
    f2.neck = vec2(0.04, 0.53);
    f2.head = f2.neck + vec2(0.035, 0.095);
    f2.handN = vec2(0.22, 0.32);
    f2.handF = vec2(0.18, 0.3);
    men = min(men, sdFigure(r2, f2, vec4(1.0, 0.0, 0.0, 0.0), 1.05) * s);
  }
  vec2 g = normalize(vec2(dFdx(men), dFdy(men)) + 1e-7);
  if (men < 0.01) {
    float rim = exp(-abs(men) / 0.0022) * max(dot(g, normalize(uSun - p)), 0.0);
    float folds = gfbm(vec2(q.x*238.-q.y*16.,q.y*13.),3);
    float drape = smoothstep(-0.1,-0.15,q.y) * smoothstep(-0.235,-0.22,q.y);
    vec3 robe = INK*(0.53+0.63*drape*(0.68+folds));
    col = mix(col, robe + SL*0.48*rim, cover(men + drape*0.0024*folds, PX));
  }
  return col;
}
