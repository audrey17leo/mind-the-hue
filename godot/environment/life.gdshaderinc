// Where London has its colour back. life_map covers the whole island; life_all is the share of the city restored.
global uniform sampler2D life_map : repeat_disable, filter_linear;
global uniform float life_all;
float life_at(vec3 w) {
	vec2 p = w.xz; float n = sin(p.x * 1.3 + 1.7 * sin(p.y * 0.9)) * sin(p.y * 1.5 + 1.3 * sin(p.x * 0.7 + w.y)) + 0.5 * sin(p.x * 3.7 + w.y * 2.0) * sin(p.y * 4.1);
	vec2 uv = (p / 0.15 + vec2(1170.0, 600.0)) / vec2(2388.0, 1668.0);
	float away = max(max(-uv.x, uv.x - 1.0), max(-uv.y, uv.y - 1.0));
	float l = texture(life_map, uv).a; l = smoothstep(0.30, 0.62, l + n * 0.09 * (1.0 - l));
	return max(mix(l, life_all, smoothstep(0.0, 0.08, away)), smoothstep(0.75, 1.0, life_all));
}
vec3 faded(vec3 c, float l) {                         // desaturated, waiting for paint
	float g = dot(c, vec3(0.3, 0.59, 0.11)); vec3 s = mix(vec3(g), c, 0.08) * vec3(1.0, 0.985, 0.97);
	return mix(mix(s, vec3(0.90, 0.885, 0.86), 0.24), c, l);
}
