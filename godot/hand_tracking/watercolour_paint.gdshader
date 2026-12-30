shader_type spatial;
render_mode cull_disabled;
#include "res://environment/life.gdshaderinc"
// Mind the Hue surface: colourless until painted.
// Paint tints the surface like a watercolour glaze, keeping the watercolour texture's own
// light and dark underneath. The white "natural" brush brings back the texture's real colours.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_albedo_tex = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_alpha_cutout = false;      // paper cut-outs: wings, tails, leaves
uniform int finish = 0;                  // what it's built of: 0 its own texture, 1 smooth stone, 2 fine cut blocks, 3 heavy blocks, 4 paving slabs, 5 long steps, 6 leaves or grass, 7 windows
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;       // the hand-painted stone, close up
uniform float triplanar_scale = 0.0;     // > 0: texture repeats per metre, projected from three sides. < 0: read the second UV set (one painted stone per block)
uniform sampler2D paint_tex : source_color, filter_linear;
uniform float colourless : hint_range(0.0, 1.0) = 0.9;
uniform float paper_warmth : hint_range(0.0, 0.2) = 0.05;

varying vec3 obj_pos;
varying vec3 obj_nrm;
varying vec2 stone_uv;
varying vec3 world_pos;

// colour blooms spreading back through the scene (colour_bloom.gd): xyz centre, w radius in metres
uniform vec4 blooms[48];
uniform bool canvas = true;                 // false: ground, glass, lamps; never grey, never painted
uniform vec4 wash_pos[8];                   // the players' washes on this part: xyz centre, w radius (metres)
uniform vec4 wash_col[8];                   // rgb pigment, a strength
uniform int wash_count = 0;
uniform bool wet_paint = false;              // the brushed paint from paint_water.gd
uniform sampler2D water : filter_linear, repeat_disable;
uniform vec3 water_from = vec3(0.0);
uniform float water_cell = 0.3;
uniform vec3 water_dims = vec3(8.0);
uniform float water_across = 1.0;
uniform sampler2D brushwork : repeat_enable, filter_linear_mipmap_anisotropic;    // real watercolour, so painted walls have paint on them
uniform vec3 pigment_a = vec3(1.0);          // the two players' own colours, still showing where they didn't fully mix
uniform vec3 pigment_b = vec3(1.0);
instance uniform float pulse = 0.0;           // glows when a brush is over it
uniform int bloom_count = 0;
uniform float faded_lift : hint_range(0.0, 0.8) = 0.30;   // how washed out the grey world looks

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float vnoise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

vec4 water_slice(vec3 q, float z) {
	vec2 tile = vec2(mod(z, water_across), floor(z / water_across)); vec2 sheet = vec2(water_dims.x * water_across, water_dims.y * ceil(water_dims.z / water_across));
	return textureLod(water, (tile * water_dims.xy + clamp(q.xy, vec2(0.5), water_dims.xy - 0.5)) / sheet, 0.0);
}
vec4 water_at(vec3 w) {                      // read the box of cells smoothly, between slices too
	vec3 q = (w - water_from) / water_cell; if (any(lessThan(q, vec3(0.0))) || any(greaterThan(q, water_dims))) return vec4(0.0);
	float z = clamp(q.z - 0.5, 0.0, water_dims.z - 1.001); float a = floor(z); return mix(water_slice(q, a), water_slice(q, a + 1.0), z - a);
}

void vertex() {
	obj_pos = VERTEX;
	obj_nrm = NORMAL;
	stone_uv = UV2;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 triplanar(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 x = texture(albedo_tex, vec2(p.z, -p.y)).rgb;
	vec3 y = texture(albedo_tex, vec2(p.x, p.z)).rgb;
	vec3 z = texture(albedo_tex, vec2(p.x, -p.y)).rgb;
	return x * w.x + y * w.y + z * w.z;
}

float hash2(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 9321.7); }
vec3 daub(vec2 uv, float seed) {              // a patch of the stone painting, a different one for every block
	vec2 o = vec2(fract(seed * 7.31), fract(seed * 3.77)); vec3 mean = textureLod(stone, vec2(0.5), 9.0).rgb;
	return texture(stone, uv * 0.42 + o).rgb / mean * 0.62 + texture(stone, uv.yx * 0.13 + o.yx).rgb / mean * 0.38;
}
vec3 stonework(vec3 p, vec3 n) {
	vec3 a = abs(n); vec2 uv = a.y > max(a.x, a.z) ? p.xz : a.x > a.z ? p.zy : p.xy; bool flat_ = a.y > max(a.x, a.z);
	const vec3 COOL = vec3(0.60, 0.57, 0.56); const vec3 WARM = vec3(0.80, 0.70, 0.55); const vec3 PAPER = vec3(0.90, 0.87, 0.80);
	if (finish == 1) return mix(COOL, WARM, 0.72) * 1.06 * pow(daub(uv, 0.3), vec3(0.95));
	if (finish == 4) { float s = stone_uv.x; return mix(COOL, WARM, 0.25 + 0.65 * fract(s * 5.7)) * (0.80 + 0.22 * fract(s * 11.3)) * pow(daub(uv, s), vec3(1.10)); }
	vec2 size = finish == 3 ? vec2(1.25, 0.64) : finish == 5 ? vec2(3.4, 50.0) : vec2(1.75, 0.80);
	if (flat_ && finish != 5) size = vec2(1.6, 1.3);
	vec2 q = uv + (vec2(vnoise3(p * 1.6), vnoise3(p * 1.6 + 7.0)) - 0.5) * (finish == 3 ? 0.06 : 0.025);      // a ruler was never used
	float row = floor(q.y / size.y); if (finish == 5) row = floor(p.y / 0.13 + 0.5) + floor(p.z / 0.36) * 3.0;
	float along = q.x / size.x + 0.5 * mod(row, 2.0) + 0.22 * hash2(vec2(row, 3.0)); float col = floor(along); float s = hash2(vec2(col, row) + (a.x > a.z ? 17.0 : 0.0));
	vec2 f = vec2(fract(along), fract(q.y / size.y)); vec2 e = min(f, 1.0 - f) * size; if (finish == 5) e.y = 9.0;
	float d = min(e.x, e.y); float r = finish == 3 ? 0.10 : 0.03; vec2 k = max(vec2(r) - e, 0.0); if (k.x > 0.0 && k.y > 0.0) d = r - length(k);     // slightly rounded corners
	vec3 c = mix(COOL, WARM, 0.35 + 0.60 * s) * (0.90 + 0.18 * fract(s * 13.7)) * pow(daub(uv, s), vec3(finish == 3 ? 1.25 : 1.10));
	float rough = vnoise3(p * 9.0);
	if (finish == 3) {                          // thick blocks: bare paper between them, paint pooled dark along the lower edge
		c *= 1.0 - 0.34 * (1.0 - smoothstep(0.03, 0.17, d)) * (0.45 + 0.55 * step(f.y, 0.5)) * (0.6 + 0.6 * rough); return mix(PAPER, c, smoothstep(0.012, 0.030, d + (rough - 0.5) * 0.016));
	}
	float line = (1.0 - smoothstep(0.006, 0.022, d)) * smoothstep(0.22, 0.45, vnoise3(p * 1.3) * 0.7 + rough * 0.3);      // a fine brush line that runs out in places
	return c * (1.0 - 0.36 * line) * (1.0 - 0.10 * (1.0 - smoothstep(0.02, 0.14, d)));
}
void fragment() {
	vec3 base = albedo_color.rgb; vec3 glow_ = vec3(0.0);
	if (use_alpha_cutout && use_albedo_tex) {
		ALPHA = texture(albedo_tex, UV).a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	if (finish >= 1 && finish <= 5) base = stonework(world_pos, obj_nrm) * mix(vec3(1.0), albedo_color.rgb / 0.96, finish == 1 ? 1.0 : 0.0);
	else if (use_albedo_tex) {
		if (triplanar_scale > 0.0) {
			base *= triplanar(obj_pos * triplanar_scale, obj_nrm);
		} else if (triplanar_scale < 0.0) {
			base *= texture(albedo_tex, stone_uv).rgb;
		} else {
			base *= texture(albedo_tex, UV).rgb;
		}
	}
	if (!canvas) {
		float alive = life_at(world_pos);
		if (finish == 7) {                       // the lights come on as the building wakes
			float room = stone_uv.x; float lit = smoothstep(room * 0.7, room * 0.7 + 0.25, alive - 0.05) * step(0.22, fract(room * 7.7)); float w2 = vnoise3(world_pos * 1.4);
			base = mix(vec3(0.13, 0.17, 0.30), vec3(0.24, 0.30, 0.46), w2); base = mix(base, vec3(0.95, 0.70, 0.34), lit * 0.9); glow_ = vec3(1.0, 0.66, 0.26) * lit * (0.25 + 0.30 * w2);
		}
		ALBEDO = faded(base, alive);
	} else {
		float lum = dot(base, vec3(0.299, 0.587, 0.114));
		vec3 grey = mix(faded(base, 0.0), vec3(0.93, 0.90, 0.85), finish == 6 ? 0.04 : finish == 0 ? faded_lift : faded_lift * 0.45);     // the lighter version of itself, waiting for paint

		grey = mix(grey, vec3(1.0, 0.985, 0.95) * (0.66 + 0.55 * lum), wash_count > 1 ? wash_col[0].a * 0.85 : 0.0);   // paint sits on bright paper
		float jag = (vnoise3(world_pos * 1.1) - 0.5) * 1.0 + (vnoise3(world_pos * 3.7) - 0.5) * 0.35;
		vec3 col = grey;
		// each wash is a transparent glaze: layers multiply like real watercolour, so yellow over blue makes green
		for (int i = 0; i < wash_count; i++) {
			float r = wash_pos[i].w;
			if (r <= 0.0) continue;
			float e = r - distance(world_pos, wash_pos[i].xyz) + jag * min(r, 2.0) * 0.45;
			float cov = smoothstep(0.0, 0.25, e);
			float tide = smoothstep(0.0, 0.06, e) * (1.0 - smoothstep(0.06, 0.3, e));
			float k = wash_col[i].a;
			col *= mix(vec3(1.0), wash_col[i].rgb, k * cov);
			col *= 1.0 - 0.14 * tide * k;
		}

		float wet = wash_count > 0 ? wash_col[0].a * smoothstep(0.0, 0.25, wash_pos[0].w - distance(world_pos, wash_pos[0].xyz) + jag * 0.8) : 0.0;
		if (wet > 0.001) {
			vec3 an = abs(obj_nrm); an = pow(an, vec3(4.0)); an /= an.x + an.y + an.z; vec3 q = world_pos * 0.16;
			vec3 bw = texture(brushwork, q.zy).rgb * an.x + texture(brushwork, q.xz).rgb * an.y + texture(brushwork, q.xy).rgb * an.z;
			float pool = bw.g;                   // 0 thin and pale, 1 where the pigment gathered
			float who = smoothstep(0.38, 0.62, vnoise3(world_pos * 0.21 + 3.0) * 0.7 + vnoise3(world_pos * 0.63) * 0.3);
			float lc = dot(col, vec3(0.3, 0.59, 0.11)); vec3 own = mix(pigment_a, pigment_b, who); own *= lc / max(dot(own, vec3(0.3, 0.59, 0.11)), 0.05);
			col = mix(col, own, 0.68 * wet); // more pigment means richer, never greyer
			float top = max(col.r, max(col.g, col.b));
			vec3 hue = col / max(top, 0.05);
			vec3 painted = top * mix(mix(hue, vec3(1.0), 0.16), pow(hue, vec3(2.1)), pool);
			col = mix(col, painted, wet);
		}

		if (wet_paint) {
			// Aquarelle's trick: look the paint up a little to one side, pushed about by a big noise and a small one, so every edge bleeds
			float s = water_cell; float n1 = vnoise3(world_pos / (s * 5.0)) * 6.283; float n2 = vnoise3(world_pos / (s * 1.25) + 9.0) * 6.283; float n3 = vnoise3(world_pos / (s * 0.42) + 4.0) * 6.283;
			vec3 push = vec3(cos(n1), sin(n1), sin(n1 + 2.0)) * s * 1.5 + vec3(cos(n2), sin(n2), cos(n2 + 1.0)) * s * 0.60 + vec3(cos(n3), sin(n3), sin(n3)) * s * 0.22;
			vec4 w = water_at(world_pos + push); vec4 soft = water_at(world_pos + push * 0.4);
			float edge = 0.115; float cover = smoothstep(edge, edge + 0.055, w.a);
			if (cover > 0.001) {
				vec3 an = pow(abs(obj_nrm), vec3(4.0)); an /= an.x + an.y + an.z; vec3 q = world_pos * (0.05 / s);
				vec3 bw = texture(brushwork, q.zy).rgb * an.x + texture(brushwork, q.xz).rgb * an.y + texture(brushwork, q.xy).rgb * an.z;
				float rim = cover * (1.0 - smoothstep(edge + 0.05, edge + 0.20, w.a));              // pigment carried to the edge as it dries
				float amount = 0.62 + 0.38 * smoothstep(0.15, 0.9, soft.a);
				float depth = amount * (0.58 + 0.72 * bw.g) + rim * 0.42;                         // pools and thin places
				vec3 ink = soft.rgb / max(soft.a, 0.02); ink = mix(ink, w.rgb / max(w.a, 0.02), 0.5);
				float form = clamp(lum / (finish == 0 || finish == 6 ? 0.80 : 0.62), 0.45, 1.12);                                      // the stonework still shows through the glaze
				vec3 paper = mix(vec3(1.0, 0.985, 0.95), vec3(1.0, 0.985, 0.95) * form, 0.70);
				vec3 painted = paper * exp(-ink * depth * 0.95);
				col = mix(col, painted, cover); glow_ = painted * cover * 0.16;             // light coming back through the paint, off the white paper
			}
		}

		// the older restore blooms and brush layer still work if anything feeds them
		float bloom = 0.0;
		for (int i = 0; i < bloom_count; i++) {
			float r = blooms[i].w;
			if (r <= 0.0) continue;
			float e = r - distance(world_pos, blooms[i].xyz) + jag * min(r, 1.5) * 0.7;
			bloom = max(bloom, smoothstep(0.0, 0.3, e));
		}
		vec4 paint = texture(paint_tex, UV);
		float natural = smoothstep(0.85, 0.98, min(paint.r, min(paint.g, paint.b)));
		float pa = clamp(paint.a, 0.0, 1.0);
		col = mix(col, base, max(bloom, pa * natural));
		vec3 tinted = paint.rgb * (0.4 + 0.8 * lum);
		ALBEDO = mix(col, tinted, pa * (1.0 - natural));
	}
	EMISSION = vec3(1.0, 0.86, 0.62) * pulse + glow_;
	ROUGHNESS = 0.9;
}
