shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Wet paint, running. The space round a landmark is a box of little cells, laid out flat as a sheet of slices.
// Every frame each cell trades paint with the six next to it: thick paint pushes into thin, so a stroke creeps
// outwards with a sharp wet front, two colours run together where they meet, heavy paint drips, and it stops by itself.
// rgb is pigment (how much of each light it soaks up, times amount), a is the amount of paint.
uniform sampler2D prev : filter_nearest, repeat_disable;
uniform ivec3 dims = ivec3(8);
uniform int across = 1;
uniform vec4 dabs[24];                    // cell x y z, radius in cells
uniform vec4 inks[24];                    // pigment, amount
uniform int dab_count = 0;
uniform float flow = 0.15;
uniform float drip = 0.05;
uniform bool wipe = false;
float hash(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
vec4 cell(ivec3 c) {
	if (any(lessThan(c, ivec3(0))) || any(greaterThanEqual(c, dims))) return vec4(0.0);
	return texelFetch(prev, ivec2((c.z % across) * dims.x + c.x, (c.z / across) * dims.y + c.y), 0);
}
float pass_(vec3 c) { return 0.35 + 1.3 * mix(hash(floor(c * 0.34)), hash(c + 7.0), 0.45); }       // rough paper lets some places drink faster
void fragment() {
	ivec2 px = ivec2(FRAGCOORD.xy); ivec3 c = ivec3(px.x % dims.x, px.y % dims.y, (px.y / dims.y) * across + px.x / dims.x);
	vec4 me = wipe ? vec4(0.0) : cell(c); vec4 sum = me;
	if (c.z < dims.z && !wipe) {
		ivec3 step_[6] = { ivec3(1, 0, 0), ivec3(-1, 0, 0), ivec3(0, 0, 1), ivec3(0, 0, -1), ivec3(0, 1, 0), ivec3(0, -1, 0) };
		for (int i = 0; i < 6; i++) {
			vec4 n = cell(c + step_[i]); float thick = max(n.a, me.a); float q = flow * max(thick - 0.06, 0.0) * (n.a - me.a) * pass_(vec3(min(c, c + step_[i])));
			if (i == 4) q += drip * max(n.a - 0.75, 0.0) * step(0.62, hash(vec3(float(c.x), 3.0, float(c.z))));
			if (i == 5) q -= drip * max(me.a - 0.75, 0.0) * step(0.62, hash(vec3(float(c.x), 3.0, float(c.z))));
			vec4 from = q > 0.0 ? n : me; sum += vec4(from.rgb / max(from.a, 0.001), 1.0) * q;
		}
		for (int i = 0; i < dab_count; i++) {
			float d = distance(vec3(c), dabs[i].xyz) / max(dabs[i].w, 0.5); if (d >= 1.0) continue;
			float k = inks[i].a * (1.0 - smoothstep(0.25, 1.0, d)); sum += vec4(inks[i].rgb * k, k);
		}
		if (sum.a > 1.25) sum *= 1.25 / sum.a;
	}
	COLOR = max(sum, vec4(0.0));
}
