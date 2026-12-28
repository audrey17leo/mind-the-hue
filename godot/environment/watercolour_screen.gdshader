shader_type canvas_item;
// The last coat: turns the finished frame into a watercolour painting.
// 1. outlines waver, as if drawn by hand   2. detail melts into flat dabs of paint (a Kuwahara filter)
// 3. pigment pools dark at the edge of each dab   4. granulation, and white paper showing through the lights
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D brush : repeat_enable, filter_linear;
uniform float dab : hint_range(0.0, 3.0) = 0.85;
uniform float waver : hint_range(0.0, 8.0) = 2.6;
uniform float pooling : hint_range(0.0, 2.0) = 0.9;
uniform float paper : hint_range(0.0, 2.0) = 1.0;
void sector(vec2 uv, vec2 px, vec2 d, inout vec3 best, inout float low, inout vec3 hi, inout vec3 lo) {
	vec3 m = vec3(0.0); vec3 q = vec3(0.0);
	for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) { vec3 c = textureLod(screen, uv + vec2(float(i), float(j)) * d * px, 0.0).rgb; m += c; q += c * c; }
	m /= 16.0; q = abs(q / 16.0 - m * m); float v = q.r + q.g + q.b;
	if (v < low) { low = v; best = m; }
	hi = max(hi, m); lo = min(lo, m);
}
void fragment() {
	float k = 1.0 / (SCREEN_PIXEL_SIZE.y * 720.0); vec2 px = SCREEN_PIXEL_SIZE * k * 1.25 * dab; vec2 paper_uv = FRAGCOORD.xy / k / 1024.0;
	vec3 n = texture(brush, paper_uv * 2.3).rgb; vec3 n2 = texture(brush, paper_uv.yx * 5.1 + 0.4).rgb;
	vec2 uv = SCREEN_UV + (vec2(n.g + n2.g, texture(brush, paper_uv * 2.3 + 0.5).g + n2.r) - 1.0) * SCREEN_PIXEL_SIZE * k * waver * 2.0;
	vec3 c = vec3(0.0), hi = vec3(0.0), lo = vec3(1.0); float low = 1e9;
	sector(uv, px, vec2(1, 1), c, low, hi, lo); sector(uv, px, vec2(-1, 1), c, low, hi, lo); sector(uv, px, vec2(1, -1), c, low, hi, lo); sector(uv, px, vec2(-1, -1), c, low, hi, lo);
	float e = dot(hi - lo, vec3(0.333)); float darker = smoothstep(0.02, -0.10, dot(c - (hi + lo) * 0.5, vec3(0.333)));
	c = mix(c, c * c * 0.85, clamp(e * 3.2, 0.0, 0.8) * darker * pooling);
	float lum = dot(c, vec3(0.3, 0.6, 0.1)); float grain = n2.b; float pool = texture(brush, paper_uv * 1.1 + 0.2).g;
	c = pow(max(c, vec3(0.0)), vec3(1.0 + (grain - 0.5) * 0.55 * paper * (1.0 - lum * 0.5) + (pool - 0.5) * 0.30));      // pigment settling
	float bare = smoothstep(0.62, 1.0, lum) * smoothstep(0.45, 0.75, grain); c = mix(c, vec3(1.0, 0.985, 0.95), bare * 0.55 * paper);
	vec2 b = min(SCREEN_UV, 1.0 - SCREEN_UV) / SCREEN_PIXEL_SIZE / k; float rim = min(b.x, b.y) + (n.g - 0.5) * 46.0 + (n2.r - 0.5) * 16.0;
	c = mix(vec3(0.985, 0.97, 0.935), c, smoothstep(-6.0, -1.0, rim)); c *= 1.0 - 0.18 * smoothstep(-3.0, -1.0, rim) * smoothstep(5.0, -1.0, rim);      // the painting stops short of the page edge
	COLOR = vec4(c * vec3(1.0, 0.995, 0.975), 1.0);
}
