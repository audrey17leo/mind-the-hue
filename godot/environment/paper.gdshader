shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://environment/life.gdshaderinc"
// Painted paper. `paint` is a swatch cut from the Higgsfield watercolour sheets. Every strip of paper takes its
// own random patch of it, so no two leaves match. The mesh colours only steer it lighter, darker or snowier.
// UV2.x is a random number per strip, UV2.y is 1 on cut strips and 0 on solid shapes.
uniform sampler2D paint : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float own : hint_range(0.0, 1.0) = 0.55;       // how much of the swatch's own colour to keep
uniform vec2 patch_size = vec2(0.34, 0.42);
uniform vec2 metres = vec2(0.45, 0.45);
uniform vec3 paper_white : source_color = vec3(0.98, 0.96, 0.92);
uniform float glow = 0.0;
uniform bool keep_colour = false;
varying float tint; varying vec3 where;
void vertex() { where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; tint = fract(sin(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2))) * 437.5); }
void fragment() {
	float strip = step(0.5, UV2.y);
	vec2 at = fract(vec2(UV2.x * 7.31 + tint, UV2.x * 3.17 + tint * 2.0));
	vec2 uv = mix(UV * metres + at, at + UV * patch_size, strip);
	vec3 p = texture(paint, uv).rgb;
	vec3 mean = textureLod(paint, vec2(0.5), 9.0).rgb;
	vec3 c = COLOR.rgb;
	vec3 led = c * mix(vec3(1.0), p / max(mean, vec3(0.03)), 0.85);
	float snow = smoothstep(0.55, 0.8, min(c.r, min(c.g, c.b)));
	vec3 a = mix(led, p * (0.55 + 0.9 * dot(c, vec3(0.3, 0.6, 0.1)) / max(dot(mean, vec3(0.3, 0.6, 0.1)), 0.05) * 0.5), own * (1.0 - snow));
	float e = strip * smoothstep(0.80, 0.98, max(abs(UV.x * 2.0 - 1.0), UV.y));   // pigment dried along the cut edge
	a = mix(a, a * a * 1.1, e * 0.45);
	a *= 0.94 + 0.12 * tint;
	float alive = keep_colour ? 1.0 : life_at(where); a = faded(a, alive);
	ALBEDO = clamp(a, 0.0, 0.97); ROUGHNESS = 1.0; EMISSION = c * glow * (0.12 + 0.88 * alive);
}
void light() {                                                                    // soft light that wraps round paper
	float w = clamp((dot(NORMAL, LIGHT) + 0.3) / 1.3, 0.0, 1.0);
	DIFFUSE_LIGHT += w * ATTENUATION * LIGHT_COLOR / PI;
}
