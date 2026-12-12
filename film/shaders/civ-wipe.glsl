// A date palm passes close enough to hide the join between the fields and Uruk.
#include <illustration>
#include <sdf>
in vec2 vUv; out vec4 fragColor;
uniform vec2 uRes; uniform float uAspect, uGTime;
uniform float uX;        // the object's centre line in the picture
uniform vec2 uSun;
uniform float uElev;
uniform float uBlur;     // defocus, in pixels

void main() {
  vec2 p = centered(vUv, uAspect);
  float px = 1.0 / uRes.y;
  vec2 q = p - vec2(uX, 0.0);
  float aa = px * uBlur;
  float d = 1e9;
  vec3 tint = vec3(0.0);          // light on the surface (texture, lit edges)
  SkyTone st = skyTone(uElev);
  vec3 ink = vec3(0.012, 0.01, 0.012);
  // Date palm: a trunk curving up through the frame, its old leaf bases in a diamond pattern,
  // fronds arching out at the top.
  float cx = 0.03 * q.y * q.y - 0.02 * q.y;
  float r = 0.075 - 0.012 * q.y;
  d = abs(q.x - cx) - r;
  float dia = abs(fract((q.y * 18.0) + (q.x - cx) * 6.0) - 0.5) + abs(fract((q.y * 18.0) - (q.x - cx) * 6.0) - 0.5);
  tint = st.glow * 0.035 * smoothstep(0.35, 0.6, dia);
  vec2 crown = vec2(cx + 0.02, 0.36);
  for (int i = 0; i < 7; i++) {
    float a = -0.3 + float(i) * 0.55;
    vec2 dir = vec2(cos(a), sin(a) * 0.5 + 0.2);
    vec2 tip = crown + dir * 0.6 + vec2(0.0, -0.25 * abs(dir.x));
    d = min(d, sdBezierTaper(q, crown, crown + dir * 0.3 + vec2(0.0, 0.08), tip, 0.03, 0.004));
  }
  float a = cover(d, aa);
  // A rim of light on the edge facing the sun (the object is backlit).
  float rim = exp(-abs(d) / (aa * 1.5)) * max(dot(normalize(vec2(1.0, 0.0) * sign(uSun.x - uX + 1e-4)), vec2(sign(q.x), 0.0)), 0.0);
  vec3 col = ink + tint + st.glow * 0.08 * rim;
  fragColor = vec4(col * a, a);
}
