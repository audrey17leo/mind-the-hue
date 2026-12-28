shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://environment/life.gdshaderinc"
uniform sampler2D paint : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = vec2(UV.x * 0.8, UV.y * 0.5 - TIME * 0.22); vec3 a = texture(paint, p).rgb;
	float s = texture(brush, vec2(UV.x * 0.5, UV.y * 0.05 - TIME * 0.10).yx * vec2(1.0, 0.7)).b;
	a = mix(a, vec3(0.95, 0.99, 1.0), smoothstep(0.35, 0.75, s) * 0.8);
	float edge = abs(UV.x * 2.0 - 1.0) + (s - 0.5) * 0.5; if (edge > 0.92) discard;
	a = faded(a, life_at(w)); ALBEDO = a; EMISSION = a * 0.18;
}
