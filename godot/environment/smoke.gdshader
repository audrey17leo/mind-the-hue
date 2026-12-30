shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Chimney smoke as wet blots of watercolour: each puff blooms, dries with a darker edge, then breaks up into the paper.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;      // red tooth, green settled pigment, blue dried edges
uniform vec3 pale : source_color = vec3(0.96, 0.93, 0.93);
uniform vec3 cool : source_color = vec3(0.60, 0.62, 0.80);
uniform vec3 warm : source_color = vec3(0.90, 0.68, 0.72);
varying float age; varying float seed;
void vertex() {
	age = INSTANCE_CUSTOM.y; seed = fract(INSTANCE_CUSTOM.z * 7.13 + 0.17);
	float a = seed * 6.28 + age * (seed - 0.5) * 1.6; float s = sin(a), c = cos(a);
	VERTEX.xy = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * vec2(1.0, 0.86);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float ang = atan(p.y, p.x);
	vec3 big = texture(grain, UV * 0.22 + seed * vec2(3.7, 1.9)).rgb; vec3 fine = texture(grain, UV * 0.7 + seed).rgb;
	float lobes = 0.10 * sin(ang * 3.0 + seed * 20.0) + 0.06 * sin(ang * 5.0 - seed * 31.0);
	float d = length(p) + lobes + (big.g - 0.5) * 0.55 + (fine.g - 0.5) * 0.16;          // how far out in the blot
	float reach = 0.74 - 0.10 * smoothstep(0.5, 1.0, age);
	float body = 1.0 - smoothstep(reach - 0.05, reach, d);
	float rim = smoothstep(reach - 0.20, reach - 0.03, d) * body;                        // pigment pushed to the edge as it dries
	float gone = smoothstep(0.45, 1.0, age);
	body *= smoothstep(gone * 1.05 - 0.12, gone * 1.05 + 0.10, big.g * 0.55 + fine.r * 0.45 + 0.10 * (1.0 - gone));      // breaks up through the paper grain
	vec3 wash = mix(cool, warm, smoothstep(0.35, 0.65, big.r + (UV.x - 0.5) * 0.4));
	ALBEDO = mix(pale, wash, clamp(0.22 + rim * 0.55 + (fine.g - 0.5) * 0.7, 0.05, 0.9));
	ALPHA = clamp(body * (0.62 + rim * 0.30 + (fine.r - 0.5) * 0.25), 0.0, 0.92) * smoothstep(0.0, 0.04, age) * (1.0 - smoothstep(0.85, 1.0, age));
}
