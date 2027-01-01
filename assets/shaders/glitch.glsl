extern number time;
extern number intensity;
float rnd(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  float row = floor(uv.y * 24.0); float t = floor(time * 12.0);
  float off = step(0.82, rnd(vec2(row, t))) * (rnd(vec2(t, row)) - 0.5) * 0.12 * intensity;
  vec2 u = vec2(uv.x + off, uv.y);
  return vec4(Texel(tex, u + vec2(off * 0.3, 0.0)).r, Texel(tex, u).g, Texel(tex, u - vec2(off * 0.3, 0.0)).b, 1.0) * c;
}
