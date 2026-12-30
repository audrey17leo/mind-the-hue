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

void fragment() {
	vec3 base = albedo_color.rgb; vec3 glow_ = vec3(0.0);
	if (use_alpha_cutout && use_albedo_tex) {
		ALPHA = texture(albedo_tex, UV).a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
	if (use_albedo_tex) {
		if (triplanar_scale > 0.0) {
			base *= triplanar(obj_pos * triplanar_scale, obj_nrm);
		} else if (triplanar_scale < 0.0) {
			base *= texture(albedo_tex, stone_uv).rgb;
		} else {
			base *= texture(albedo_tex, UV).rgb;
		}
	}
	if (!canvas) {
		ALBEDO = faded(base, life_at(world_pos));
	} else {
		float lum = dot(base, vec3(0.299, 0.587, 0.114));
		vec3 grey = mix(faded(base, 0.0), vec3(0.93, 0.90, 0.85), faded_lift);     // the lighter version of itself, waiting for paint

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
				float form = clamp(lum / 0.80, 0.45, 1.12);                                      // the stonework still shows through the glaze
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
