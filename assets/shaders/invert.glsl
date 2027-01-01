extern number time;
extern number intensity;
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  vec4 p = Texel(tex, uv); return vec4(mix(p.rgb, 1.0 - p.rgb, intensity), 1.0) * c;
}
