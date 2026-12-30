shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://environment/life.gdshaderinc"
// Watercolour on paper, for the Pebbles and their house. Red is paper tooth, green is how much pigment settled, blue is the tide mark where a wash dried.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float scale = 1.5;                 // washes per metre
uniform float tooth = 7.0;                 // paper grain per wash
uniform float glow = 0.0;
uniform bool keep_colour = false;
uniform bool see_through = true;
varying vec3 at; varying vec3 nrm; varying vec3 where; varying float big;
void vertex() { at = VERTEX; nrm = NORMAL; where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; big = length(MODEL_MATRIX[0].xyz); }
vec3 tri(vec3 p, vec3 w) { return texture(grain, p.zy).rgb * w.x + texture(grain, p.xz).rgb * w.y + texture(grain, p.xy).rgb * w.z; }
void fragment() {
	if (see_through && !IN_SHADOW_PASS && in_the_way(where, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) discard;
	vec3 w = pow(abs(nrm), vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 g = tri(at * scale, w); float t = tri(at * scale * tooth + 0.37, w).r;
	vec3 c = COLOR.rgb; float top = max(c.r, max(c.g, c.b)); vec3 hue = c / max(top, 0.05);
	float pig = (g.g - 0.5) * 0.95 + g.b * 0.30 + (0.5 - t) * 0.45;          // pigment sinks into the tooth and gathers at the edge of a wash
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); pig += rim * 0.55;
	vec3 a = top * pow(hue, vec3(1.0 + 0.55 * pig)) * (1.0 - 0.13 * pig);
	a = mix(a, vec3(0.97, 0.95, 0.90), clamp(0.08 - 0.40 * pig, 0.0, 0.32));    // bare paper showing through the thin places
	if (keep_colour) a = c;
	float alive = keep_colour ? 1.0 : life_at(where);
	ALBEDO = clamp(faded(a, alive), 0.0, 0.93); ROUGHNESS = 1.0; EMISSION = c * glow * (0.12 + 0.88 * alive);
	SSS_STRENGTH = 0.0; AO = 1.0; AO_LIGHT_AFFECT = 0.0;
}
void light() {                                                                    // two washes, light and shade, with a wet edge between them
	float n = dot(NORMAL, LIGHT); vec3 w = pow(abs(nrm), vec3(4.0)); w /= w.x + w.y + w.z; float e = tri(at * scale * 1.7, w).g - 0.5;
	float s = 0.62 * smoothstep(-0.12, 0.16, n + e * 0.22) + 0.38 * clamp(n * 0.75 + 0.25, 0.0, 1.0);
	DIFFUSE_LIGHT += s * mix(0.28, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
}
