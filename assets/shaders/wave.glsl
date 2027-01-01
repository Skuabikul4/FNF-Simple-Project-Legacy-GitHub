extern number time;
extern number intensity;
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  uv.x += sin(uv.y * 18.0 + time * 4.0) * 0.008 * intensity;
  return Texel(tex, uv) * c;
}
