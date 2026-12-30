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
	vec4 s = texture(seasons, map); s = pow(max(s + s * rag * 0.8, 0.0), vec4(5.0)) + vec4(1e-5); s /= dot(s, vec4(1.0));
	// the painted squares, laid down large. Their own colours, nothing underneath.
	vec3 tw = loose(winter, p / 24.0, m); vec3 tg = loose(summer, p / 24.0, m); vec3 tp = loose(spring, p / 24.0, m); vec3 ta = loose(autumn, p / 24.0, m);
	tw = mix(textureLod(winter, vec2(0.5), 11.0).rgb * 1.10, tw * 1.08, 0.78); tg = mix(textureLod(summer, vec2(0.5), 11.0).rgb, tg, 0.80); tp = mix(textureLod(spring, vec2(0.5), 11.0).rgb, tp, 0.80); ta = mix(textureLod(autumn, vec2(0.5), 11.0).rgb, ta, 0.82);
	ta = pow(ta, vec3(0.86)) * vec3(1.06, 1.08, 1.02);
	vec3 c = tw * s.r + tg * s.g + tp * s.b + ta * s.a;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.10) * mix(0.90, 1.12, smoothstep(0.25, 0.75, n1 * 0.7 + n2 * 0.3));      // slow drifts of thinner and thicker paint
	vec3 d = texture(paths, map).rgb;
	float worn = d.g + rag * 0.10; float paved = smoothstep(0.42, 0.50, worn);
	vec3 pave = mix(loose(path, p / 14.0, m), vec3(0.62, 0.57, 0.52), 0.35) * 0.86;
	pave *= 1.0 - 0.22 * smoothstep(0.03, 0.0, abs(worn - 0.47));
	// flagstones: staggered rows, every stone its own tone, thin dark joints
	vec2 g = p * vec2(0.62, 0.80); g.x += 0.5 * mod(floor(g.y), 2.0) + 0.2 * sin(floor(g.y) * 5.1); vec2 id = floor(g); vec2 f = fract(g) + (vec2(n4, n3) - 0.5) * 0.05;
	float tone = fract(sin(dot(id, vec2(12.9, 78.2))) * 437.5); float joint = min(min(f.x, 1.0 - f.x) / 0.62, min(f.y, 1.0 - f.y) / 0.80);
	pave *= mix(vec3(0.86, 0.90, 1.02), vec3(1.16, 1.06, 0.96), tone); pave = mix(pave * 0.50, pave, smoothstep(0.02, 0.055, joint)); pave *= 1.0 + 0.10 * smoothstep(0.12, 0.06, joint);
	c = mix(c, pave, paved);
	float r = d.r * 8.0 + rag * 0.9;                                     // muddy path: dark ragged rims, pale trodden middle
	vec3 mud = loose(path, p / 18.0, m); mud = mix(mud, mud * mud * 1.05, 0.25);
	float on = smoothstep(2.05, 1.92, r); float mid = smoothstep(1.35, 0.35, r);
	vec3 pc = mix(mud, mix(c, mud, 0.35), mid * 0.30); pc *= 1.0 - 0.16 * smoothstep(0.22, 0.0, abs(r - 1.92));
	c = mix(c, pc, on * (1.0 - paved) * 0.95);
	float wet = smoothstep(0.15, -0.55, w.y + rag * 0.12); c = mix(c, c * vec3(0.55, 0.62, 0.70), wet * 0.6);
	c *= 0.985 + 0.03 * n3;
	ALBEDO = faded(c, life_at(w)); ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + 0.05) / 1.05, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI; }
