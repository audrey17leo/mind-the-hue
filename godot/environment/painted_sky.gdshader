shader_type sky;
// A loose wet-in-wet sky. Every district owns its own colours. You see each one lying in its own direction,
// and it takes over the whole sky as you walk into it.
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D painting : source_color, repeat_enable, filter_linear_mipmap;      // the day sky from the sketchbook
uniform vec4 here = vec4(0.0);                       // how much of you is in winter, summer, spring, autumn
uniform vec4 way_x = vec4(-1.0, 1.0, 1.0, -1.0);      // direction of each district from where you stand
uniform vec4 way_z = vec4(-1.0, -1.0, 1.0, 1.0);
uniform float colour : hint_range(0.0, 1.0) = 1.0;    // fades to bare paper when the city has lost its colour
const vec3 TOP[4] = { vec3(0.42, 0.58, 0.80), vec3(0.16, 0.58, 0.82), vec3(0.62, 0.60, 0.90), vec3(0.42, 0.36, 0.66) };
const vec3 MID[4] = { vec3(0.66, 0.80, 0.90), vec3(0.45, 0.80, 0.86), vec3(0.93, 0.74, 0.86), vec3(0.96, 0.60, 0.42) };
const vec3 LOW[4] = { vec3(0.90, 0.90, 0.95), vec3(0.93, 0.95, 0.80), vec3(1.00, 0.90, 0.80), vec3(1.00, 0.83, 0.50) };
const vec3 SHADE[4] = { vec3(0.72, 0.78, 0.90), vec3(0.72, 0.84, 0.92), vec3(0.88, 0.74, 0.90), vec3(0.86, 0.52, 0.54) };
const float COVER[4] = { 0.40, 0.60, 0.52, 0.55 };
float wash(vec2 p) { return texture(brush, p).g; }
void sky() {
	float up = max(EYEDIR.y, 0.0); vec2 d = normalize(EYEDIR.xz + 1e-5);
	vec4 toward = max(way_x * d.x + way_z * d.y, 0.0); toward = toward * toward * (1.0 - 0.6 * up);
	float inside = here.x + here.y + here.z + here.w; vec4 w = here * 2.6 + toward * mix(1.0, 0.22, inside) + 0.03; w /= w.x + w.y + w.z + w.w;
	vec3 top = vec3(0.0), mid = vec3(0.0), low = vec3(0.0), shade = vec3(0.0); float cover = 0.0;
	for (int i = 0; i < 4; i++) { top += TOP[i] * w[i]; mid += MID[i] * w[i]; low += LOW[i] * w[i]; shade += SHADE[i] * w[i]; cover += COVER[i] * w[i]; }
	vec2 p = EYEDIR.xz / (up + 0.22); float t = TIME * 0.0012;
	float a = wash(p * 0.09 + t); float b = wash(p.yx * 0.21 + vec2(0.3, a * 0.12)); float c = wash(p * 0.47 + 0.6 + b * 0.05);
	float e = pow(up, 0.62) + (a - 0.5) * 0.34 + (b - 0.5) * 0.10;                         // uneven, tilted washes instead of a clean gradient
	vec3 s = mix(low, mid, smoothstep(0.10, 0.42, e)); s = mix(s, top, smoothstep(0.40, 0.92, e));
	s *= 1.0 - 0.10 * smoothstep(0.02, 0.0, abs(e - 0.44)) * smoothstep(0.4, 0.7, b);      // a tide line where one wash dried first
	s = mix(s, vec3(0.99, 0.97, 0.93), 0.30 * smoothstep(0.55, 0.85, c) * (1.0 - e));      // thin paint, paper showing
	// the painting itself, once across the dome: its own blues over winter and summer, its washes and edges in the colours of the others
	vec2 q = p * 0.145 + vec2(0.31, 0.12) + t * 0.6 + (vec2(a, b) - 0.5) * 0.012; vec3 art = texture(painting, q).rgb; vec3 mean = textureLod(painting, vec2(0.5), 11.0).rgb;
	float l = dot(art, vec3(0.3, 0.59, 0.11)); float lm = dot(mean, vec3(0.3, 0.59, 0.11)); float own = smoothstep(0.20, 0.60, w.x * 0.8 + w.y); float near = smoothstep(0.02, 0.30, up);
	vec3 re = s * pow(l / lm, 0.85) * mix(vec3(1.0), (art / l) / (mean / lm), 0.30); vec3 hers = mix(art, vec3(1.0), 0.06) * mix(vec3(1.0), s / max(dot(s, vec3(0.333)), 0.1) , 0.25);
	s = mix(s, mix(re, hers, own * 0.85), near * 0.92);
	float cl = smoothstep(lm * 1.45, lm * 2.0, l + (b - 0.5) * 0.10) * smoothstep(0.0, 0.10, up);           // where the paper shows through, that's cloud
	float l2 = dot(texture(painting, q + vec2(0.012, 0.03)).rgb, vec3(0.3, 0.59, 0.11)); float under = smoothstep(-0.02, 0.16, l - l2);
	vec3 cloud = mix(vec3(1.0, 0.985, 0.955), shade, 0.55 * under + 0.12 * (1.0 - b));
	s = mix(s, cloud, cl * 0.88);
	float g = dot(s, vec3(0.3, 0.59, 0.11)); s = mix(mix(vec3(g), vec3(0.93, 0.92, 0.90), 0.55), s, colour);
	COLOR = mix(low * mix(0.93, 1.0, colour), s, smoothstep(-0.02, 0.05, EYEDIR.y));
}
