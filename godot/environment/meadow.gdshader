shader_type spatial;
render_mode cull_disabled, specular_disabled, shadows_disabled;
#include "res://environment/life.gdshaderinc"
// Meadow grass: cool shadow at the root, sunlit at the tip, swaying in the wind.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform bool bloom = false;
varying float season; varying vec3 at; varying float tall;
void vertex() {
	season = INSTANCE_CUSTOM.x; at = MODEL_MATRIX[3].xyz; tall = COLOR.r;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float h = max(VERTEX.y, 0.0);
	float g = sin(TIME * 1.6 + w.x * 0.35 + w.z * 0.22) + 0.5 * sin(TIME * 2.9 + w.x * 1.1);
	VERTEX.xz += (inverse(mat3(MODEL_MATRIX)) * vec3(0.09, 0.0, 0.05)).xz * g * h;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}
void fragment() {
	float n = texture(brush, at.xz / 23.0).g; float s = texture(brush, at.xz / 5.0 + UV * 0.2).r;
	vec3 lo = vec3(0.05, 0.34, 0.26); vec3 mid = vec3(0.24, 0.62, 0.16); vec3 hi = vec3(0.80, 0.95, 0.20);
	if (season > 1.5) { lo = vec3(0.08, 0.36, 0.36); mid = vec3(0.26, 0.68, 0.36); hi = vec3(0.86, 0.97, 0.42); }
	if (season > 2.5) { lo = vec3(0.42, 0.13, 0.20); mid = vec3(0.80, 0.36, 0.10); hi = vec3(1.0, 0.80, 0.26); }
	hi = mix(hi, season > 2.5 ? vec3(0.86, 0.30, 0.24) : vec3(0.26, 0.80, 0.60), smoothstep(0.5, 0.8, n) * 0.6);
	vec3 c = tall < 0.5 ? mix(lo, mid, tall * 2.0) : mix(mid, hi, tall * 2.0 - 1.0);
	if (bloom) { c = COLOR.rgb; EMISSION = c * 0.28; }
	float alive = life_at(at); EMISSION *= alive;
	ALBEDO = faded(c * (0.82 + 0.36 * s), alive); ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += (0.45 + 0.55 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) * mix(0.35, 1.0, ATTENUATION) * LIGHT_COLOR / PI; }
