shader_type spatial;
render_mode specular_disabled;
// The pond is the painted water square, laid down large and drifting very slowly.
uniform sampler2D paint : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz + 0.05 * vec2(sin(TIME * 0.6 + w.z * 1.1), cos(TIME * 0.5 + w.x)); vec2 q = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p; float n = texture(brush, p / 19.0 + 0.2).g;
	vec3 a = mix(texture(paint, q / 21.0).rgb, texture(paint, p.yx / 26.0 + 0.4).rgb, smoothstep(0.42, 0.58, n));
	a = mix(textureLod(paint, vec2(0.5), 11.0).rgb, a, 0.62); a = pow(a, vec3(1.7)) * vec3(0.72, 1.06, 1.08); float near = smoothstep(9.0, 3.0, length(p * vec2(0.8, 1.0))); a = mix(a * 1.08, a * vec3(0.80, 0.98, 0.94), near);        // deeper and greener round the rock
	ALBEDO = a; ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += mix(0.42, 1.0, smoothstep(0.2, 0.6, ATTENUATION)) * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * LIGHT_COLOR / PI; }
