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
uniform float fade_colour : hint_range(0.0, 1.0) = 0.86;     // how much hue is left before it is painted
uniform float fade_light : hint_range(0.0, 1.0) = 0.44;      // how much lighter it is
vec3 faded(vec3 c, float l) {                         // a lighter, softer version of the same colour, waiting for paint
	float g = dot(c, vec3(0.3, 0.59, 0.11)); vec3 s = mix(vec3(g), c, fade_colour);
	return mix(mix(s, vec3(0.94, 0.91, 0.87), fade_light), c, l);
}
// Things between the camera and the mage go stippled, so you never lose her behind a tree.
global uniform vec3 mage_at;
instance uniform float sight = 400.0;                 // metres: beyond this it hasn't appeared yet
float appear(vec3 origin, vec3 cam) { return 1.0 - smoothstep(sight - 16.0, sight - 2.0, distance(origin.xz, cam.xz)); }      // 0 not there yet, 1 all there
float speckle(vec2 px) { int b[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }; return (float(b[(int(px.y) & 3) * 4 + (int(px.x) & 3)]) + 0.5) / 16.0; }
bool in_the_way(vec3 w, vec3 cam, vec2 px) {
	if (speckle(px) > smoothstep(0.7, 1.9, distance(w, cam))) return true;      // right against the lens: melt away
	vec3 d = mage_at - cam; float t = dot(w - cam, d) / max(dot(d, d), 0.01); if (t < 0.02 || t > 0.93) return false;
	float away = length(w - (cam + d * t)); ivec2 q = ivec2(int(px.x) & 3, int(px.y) & 3); int b[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
	float k = mix(0.3, 1.0, t);      // a narrow cone from the lens, so standing under a tree still looks like standing under a tree
	return smoothstep(0.9 * k, 2.3 * k, away) < (float(b[q.y * 4 + q.x]) + 0.5) / 16.0 * 0.92;
}
