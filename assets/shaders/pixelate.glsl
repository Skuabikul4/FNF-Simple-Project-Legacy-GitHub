extern number time;
extern number intensity;
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  float s = 1.0 + 9.0 * intensity; vec2 res = vec2(1280.0, 720.0) / s;
  return Texel(tex, (floor(uv * res) + 0.5) / res) * c;
}
