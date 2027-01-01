extern number time;
extern number intensity;
vec4 effect(vec4 c, Image tex, vec2 uv, vec2 sc){
  vec2 p = uv - 0.5; vec2 q = uv + p * dot(p, p) * 0.12 * intensity;
  if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return vec4(0.0, 0.0, 0.0, 1.0);
  vec3 col = Texel(tex, q).rgb;
  col *= 1.0 - 0.18 * intensity * step(1.0, mod(sc.y, 3.0));
  col *= 1.0 - dot(p, p) * 0.7 * intensity;
  return vec4(col, 1.0) * c;
}
