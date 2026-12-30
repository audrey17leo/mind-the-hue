shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://environment/life.gdshaderinc"
// Props cut from card and painted with watercolour, the way DOGWALK's are cut from paper. `paint` is a swatch from the watercolour sheets.
uniform sampler2D paint : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;    // red tooth, green settled pigment, blue dried edges
uniform float metres = 0.9;
uniform float contrast = 0.9;
uniform float wander = 0.55;                // how far a wash drifts towards the colours next to it
uniform bool see_through = true;
varying vec3 at; varying vec3 nrm; varying vec3 where; varying float here;
void vertex() {
	here = appear(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD); VERTEX.y *= mix(0.55, 1.0, here);      // it grows up out of the paper as you come near
	 at = VERTEX; nrm = NORMAL; where = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 tri(vec3 p, vec3 w) { return texture(grain, p.zy).rgb * w.x + texture(grain, p.xz).rgb * w.y + texture(grain, p.xy).rgb * w.z; }
vec3 turn(vec3 c, float a) { vec3 k = vec3(0.57735); float s = sin(a), o = cos(a); return c * o + cross(k, c) * s + k * dot(k, c) * (1.0 - o); }
void fragment() {
	if (here < 0.999 && speckle(FRAGCOORD.xy) > here) discard;
	if (see_through && !IN_SHADOW_PASS && in_the_way(where, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) discard;
	vec3 w = pow(abs(nrm), vec3(4.0)); w /= w.x + w.y + w.z; vec3 c = COLOR.rgb;
	vec2 off = fract(vec2(UV2.x * 7.31, UV2.x * 3.17)); vec3 p = texture(paint, UV * metres + off).rgb; vec3 mean = textureLod(paint, vec2(0.5), 9.0).rgb;
	vec3 a = c * pow(clamp(p / max(mean, vec3(0.04)), 0.35, 2.2), vec3(contrast));
	vec3 g = tri(at * 0.55 + UV2.x * 3.0, w); vec3 g2 = tri(at * 1.9 + UV2.x, w); float t = tri(at * 6.0, w).r;
	a = turn(a, (g.g - 0.5) * wander + (g2.g - 0.5) * wander * 0.4);                      // red slides to orange here and plum there
	float pig = (g2.g - 0.5) * 0.55 + g2.b * 0.35 + (0.5 - t) * 0.45; float top = max(a.r, max(a.g, a.b)); vec3 hue = a / max(top, 0.05);
	a = top * pow(max(hue, vec3(0.01)), vec3(1.0 + 0.5 * pig)) * (1.0 - 0.16 * pig);
	a = mix(a, vec3(0.99, 0.96, 0.90), clamp(0.08 - 0.42 * pig, 0.0, 0.34));               // bare paper in the thin places
	a = clamp(faded(a, life_at(where)), 0.0, 0.95); ALBEDO = a; ROUGHNESS = 1.0;
}
void light() {
	float n = dot(NORMAL, LIGHT); vec3 w = pow(abs(nrm), vec3(4.0)); w /= w.x + w.y + w.z; float e = tri(at * 1.3, w).g - 0.5;
	float s = 0.55 * smoothstep(-0.08, 0.20, n + e * 0.25) + 0.45 * clamp(n * 0.8 + 0.2, 0.0, 1.0); float sh = smoothstep(0.25, 0.60, ATTENUATION + e * 0.35);
	DIFFUSE_LIGHT += s * sh * LIGHT_COLOR / PI;
}
