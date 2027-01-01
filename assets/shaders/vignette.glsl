extern number time;
extern number intensity;
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  vec4 p = Texel(tex, uv); float d = distance(uv, vec2(0.5));
  return vec4(p.rgb * (1.0 - smoothstep(0.3, 0.8, d) * intensity), 1.0) * c;
}
