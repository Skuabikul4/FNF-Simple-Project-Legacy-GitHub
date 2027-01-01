extern number time;
extern number intensity;
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  vec3 base = Texel(tex, uv).rgb; vec3 sum = vec3(0.0);
  for (int x = -2; x <= 2; x++) for (int y = -2; y <= 2; y++)
    sum += max(Texel(tex, uv + vec2(float(x), float(y)) * 0.004).rgb - 0.55, 0.0);
  return vec4(base + sum / 25.0 * 2.0 * intensity, 1.0) * c;
}
