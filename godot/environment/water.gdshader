shader_type spatial;
render_mode specular_disabled, shadows_disabled;
#include "res://environment/life.gdshaderinc"
// Inky water with the Higgsfield water wash on top, and a torn white paper rim where it meets the bank.
uniform sampler2D paint : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 deep : source_color = vec3(0.04, 0.46, 0.56);
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz; float t = TIME * 0.012;
	float n = texture(brush, p / 17.0 + t).g; float f = texture(brush, p / 4.3 - t * 1.6).g; float g = texture(brush, p / 1.9 + t).g;
	vec3 a = texture(paint, p / 15.0 + vec2(t, 0.0)).rgb; vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	float far = smoothstep(40.0, 160.0, length(VERTEX));
	a = mix(a, texture(paint, q / 23.0 - vec2(t, 0.0)).rgb, smoothstep(0.35, 0.65, n));
	a = mix(a, texture(paint, q / 95.0 + 0.2).rgb, far * 0.75);
	float z = texture(depth_tex, SCREEN_UV).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); v.xyz /= v.w;
	float y = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).y; float down = z <= 0.00001 ? 9.0 : w.y - y;
	a = mix(a, vec3(0.16, 0.66, 0.70), 0.45); vec3 c = mix(a, deep, smoothstep(0.05, 0.9, down) * (0.55 + 0.25 * n));
	float rim = down - 0.05 - (f - 0.35) * 0.32 - (g - 0.5) * 0.12;
	c = mix(c, vec3(0.93, 0.93, 0.92), smoothstep(0.03, 0.0, rim) * 0.92);
	c = mix(c, vec3(0.72, 0.82, 0.90), smoothstep(0.03, 0.0, abs(rim - 0.12)) * 0.4 * step(0.45, g));
	ALBEDO = faded(c, life_at(w)); ROUGHNESS = 1.0;
}
