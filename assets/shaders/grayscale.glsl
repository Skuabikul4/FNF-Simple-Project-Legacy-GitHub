extern number time;
extern number intensity;
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  vec4 p = Texel(tex, uv); float g = dot(p.rgb, vec3(0.299, 0.587, 0.114));
  return vec4(mix(p.rgb, vec3(g), intensity), 1.0) * c;
}
