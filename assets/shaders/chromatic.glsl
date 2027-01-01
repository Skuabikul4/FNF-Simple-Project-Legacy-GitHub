extern number time;
extern number intensity;
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  vec2 d = (uv - 0.5) * 0.018 * intensity;
  return vec4(Texel(tex, uv + d).r, Texel(tex, uv).g, Texel(tex, uv - d).b, 1.0) * c;
}
