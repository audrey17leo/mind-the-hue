shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A placeholder person: one round dab of watercolour that always faces you. Swap it for a real character later.
uniform vec3 tint : source_color = vec3(0.36, 0.56, 0.84);
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz; vec3 f = normalize(vec3(to.x, to.y * 0.6, to.z)); vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f)); vec3 up = cross(f, r);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r * length(MODEL_MATRIX[0].xyz), 0.0), vec4(up * length(MODEL_MATRIX[1].xyz), 0.0), vec4(f, 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; vec3 g = texture(grain, UV * 0.8).rgb; float a = atan(p.y, p.x);
	float d = length(p) + 0.018 * sin(a * 3.0 + 1.0) + 0.012 * sin(a * 7.0) + (g.g - 0.5) * 0.03; if (d > 0.95) discard;
	float rim = smoothstep(0.80, 0.93, d); vec3 c = mix(tint, vec3(1.0, 0.98, 0.94), clamp(0.10 + (0.5 - g.g) * 0.9 + 0.25 * smoothstep(0.7, 0.0, length(p - vec2(-0.3, -0.35))), 0.0, 0.6));
	ALBEDO = c * (1.0 - 0.28 * rim);
}
