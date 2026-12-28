shader_type spatial;
render_mode specular_disabled;
#include "res://environment/life.gdshaderinc"
// The whole island painted in one go: seasons bleed into each other, paths are muddy stains with ragged edges.
uniform sampler2D seasons : repeat_disable, filter_linear_mipmap;     // R winter, G summer, B spring, A autumn
uniform sampler2D paths : repeat_disable, filter_linear_mipmap;       // R path distance / 8 m, G paved, B shore
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D winter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D summer : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D spring : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D autumn : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D path : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 loose(sampler2D t, vec2 p, float m) {                          // two turned layers, so the repeat never shows
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	return mix(texture(t, p).rgb, texture(t, q * 0.73 + 0.37).rgb, m);
}
void fragment() {
	vec2 p = w.xz; vec2 map = (p / 0.15 + vec2(1170.0, 600.0)) / vec2(2388.0, 1668.0);
	float n1 = texture(brush, p / 31.0).g; float n2 = texture(brush, p / 9.0 + 0.3).g; float n3 = texture(brush, p.yx / 5.0).r; float n4 = texture(brush, p / 3.1).g;
	float rag = (n1 - 0.5) * 1.2 + (n2 - 0.5) * 0.9 + (n3 - 0.5) * 0.7 + (n4 - 0.5) * 0.45;
	float m = smoothstep(0.35, 0.65, n1 * 0.6 + n2 * 0.4);
	vec4 s = texture(seasons, map); s = pow(max(s + s * rag * 0.8, 0.0), vec4(5.0)); s /= max(dot(s, vec4(1.0)), 1e-4);
	vec3 white = vec3(0.95, 0.93, 0.90);
	vec3 snow = mix(white, loose(winter, p / 11.0, m), 0.28);
	vec3 c = snow * s.r + mix(loose(summer, p / 9.0, m), mix(vec3(0.10, 0.40, 0.24), vec3(0.50, 0.70, 0.12), smoothstep(0.3, 0.7, n1)), 0.62) * s.g + mix(loose(spring, p / 9.0, m), mix(vec3(0.12, 0.48, 0.36), vec3(0.60, 0.78, 0.26), smoothstep(0.3, 0.7, n1)), 0.60) * s.b + mix(loose(autumn, p / 9.0, m), mix(vec3(0.50, 0.17, 0.12), vec3(0.88, 0.50, 0.12), smoothstep(0.3, 0.7, n1)), 0.50) * s.a;
	vec3 d = texture(paths, map).rgb;
	float worn = d.g + rag * 0.42 - 0.22; float paved = smoothstep(0.42, 0.50, worn);
	vec3 pave = mix(loose(stone, p / 6.0, m), vec3(0.72, 0.58, 0.52), 0.55);
	pave *= 1.0 - 0.22 * smoothstep(0.03, 0.0, abs(worn - 0.47));
	c = mix(c, pave, paved);
	float r = d.r * 8.0 + rag * 1.9;                                     // muddy path: dark ragged rims, pale trodden middle
	vec3 mud = loose(path, p / 7.0, m); mud = mix(mud, mud * mud * 1.05, 0.55);
	float on = smoothstep(2.35, 2.05, r); float mid = smoothstep(1.35, 0.35, r);
	vec3 pc = mix(mud, mix(c, mud, 0.35), mid * 0.75); pc *= 1.0 - 0.25 * smoothstep(0.22, 0.0, abs(r - 2.05));
	c = mix(c, pc, on * (1.0 - 0.55 * paved) * 0.9);
	float wet = smoothstep(0.15, -0.55, w.y + rag * 0.12); c = mix(c, c * vec3(0.55, 0.62, 0.70), wet * 0.6);
	c *= 0.985 + 0.03 * n3;
	ALBEDO = faded(c, life_at(w)); ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + 0.12) / 1.12, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI; }
