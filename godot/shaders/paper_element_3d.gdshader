shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Translucent backlit Japanese Washi / vellum water, crystal ice, glossy lacquer oil,
// curled paper flame, organic smoke clouds & razor-thin gilded tactical inlays.
// mode: 0=Water, 1=Ice, 2=Oil, 3=Wax, 4=Blaze, 5=VellumCloud, 6=TacticalInlay

uniform int mode = 0;
uniform sampler2D surface_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_surface_tex = false;
uniform vec4 primary_color : source_color = vec4(0.14, 0.70, 0.88, 0.90);
uniform vec4 accent_color : source_color = vec4(0.78, 0.96, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 6.0) = 0.45;
uniform float flow_speed : hint_range(0.0, 6.0) = 1.1;
uniform vec2 flow_dir = vec2(1.0, 0.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (mode == 4) {
		float tip = clamp(1.0 - UV.y, 0.0, 1.0);
		float w = sin(TIME * 7.2 + v_world_pos.x * 4.1 + v_world_pos.z * 3.7 + UV.y * 5.0);
		VERTEX.x += w * 0.048 * tip;
		VERTEX.z += cos(TIME * 6.0 + v_world_pos.z * 4.5) * 0.036 * tip;
	} else if (mode == 5) {
		VERTEX.y += sin(TIME * 1.6 + v_world_pos.x * 1.9 + v_world_pos.z * 2.1) * 0.028;
	}
}

void fragment() {
	vec3 col = primary_color.rgb;
	float alpha = primary_color.a;
	vec3 em = vec3(0.0);
	float rough = 0.35;
	float met = 0.0;
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.5);

	if (mode == 0) {
		// Luminous handcrafted Washi-vellum cerulean water with subtle flowing caustics & sky IBL glint
		vec2 wuv = v_world_pos.xz * 0.62 - flow_dir * TIME * flow_speed * 0.09;
		vec2 wuv2 = v_world_pos.xz * 1.15 + vec2(flow_dir.y, -flow_dir.x) * TIME * flow_speed * 0.05;
		if (use_surface_tex) {
			vec3 wt = texture(surface_tex, wuv).rgb;
			vec3 wt2 = texture(surface_tex, wuv2).rgb;
			col = mix(primary_color.rgb, mix(wt, wt2, 0.32), 0.78);
			NORMAL_MAP = texture(surface_normal_tex, wuv).rgb;
			NORMAL_MAP_DEPTH = 0.75;
		} else {
			float wave = sin(wuv.x * 9.0 + sin(wuv.y * 7.0)) * 0.5 + 0.5;
			col = mix(primary_color.rgb, accent_color.rgb, smoothstep(0.68, 0.94, wave) * 0.50);
		}
		float rim_foam = smoothstep(0.41, 0.49, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
		col = mix(col, accent_color.rgb, fres * 0.28 + rim_foam * 0.38);
		em = accent_color.rgb * (rim_foam * 0.14 + emission_strength * 0.14);
		rough = 0.10;
		SPECULAR = 0.85;
	} else if (mode == 1) {
		// Faceted translucent crystalline ice slab with sharp specular frost glints
		float facet = abs(sin(UV.x * 11.0 + UV.y * 7.5)) * 0.5 + 0.5;
		float edge_frost = smoothstep(0.38, 0.49, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
		col = mix(primary_color.rgb, accent_color.rgb, fres * 0.52 + facet * 0.22 + edge_frost * 0.42);
		em = mix(primary_color.rgb, accent_color.rgb, 0.6) * (0.14 + fres * 0.32 + edge_frost * 0.24) * emission_strength;
		rough = 0.08;
		SPECULAR = 0.92;
	} else if (mode == 2) {
		// Glossy dark petroleum amber-obsidian lacquer oil slick (subtle warm iridescent gleam)
		float swirl = vnoise(v_world_pos.xz * 3.0 + vec2(TIME * 0.20, -TIME * 0.15));
		vec3 irid = mix(vec3(0.26, 0.15, 0.07), vec3(0.12, 0.24, 0.28), swirl);
		col = mix(primary_color.rgb, irid, fres * 0.45 + 0.12);
		rough = 0.16;
		met = 0.08;
		SPECULAR = 0.88;
	} else if (mode == 3) {
		// Sculpted thick matte beeswax seal with pressed rim
		float ring = smoothstep(0.30, 0.48, length(UV - vec2(0.5)));
		col = mix(primary_color.rgb, accent_color.rgb, ring * 0.32);
		rough = 0.72;
	} else if (mode == 4) {
		// Crisp backlit curled paper flame (vivid warm core, clean glow without white blowout)
		float grad = clamp(UV.y, 0.0, 1.0);
		float flick = 0.84 + 0.16 * sin(TIME * 11.0 + v_world_pos.x * 5.0);
		col = mix(accent_color.rgb, primary_color.rgb, smoothstep(0.15, 0.85, 1.0 - grad));
		em = col * emission_strength * flick * (0.75 + 0.45 * grad);
		rough = 0.50;
	} else if (mode == 5) {
		// Billowing organic multi-octave FBM vellum cloud (soft irregular puffs, zero ugly flat circles!)
		vec2 q = (UV - vec2(0.5)) * 2.0;
		float rad = length(q);
		float n1 = vnoise(UV * 4.5 + v_world_pos.xz * 0.7 + vec2(TIME * 0.25, -TIME * 0.16));
		float n2 = vnoise(UV * 9.0 - vec2(TIME * 0.18, TIME * 0.22));
		float puff = n1 * 0.65 + n2 * 0.35;
		float mask = smoothstep(0.95, 0.32, rad + (puff - 0.5) * 0.48);
		col = mix(primary_color.rgb, accent_color.rgb, smoothstep(0.35, 0.85, puff) * 0.42 + fres * 0.22);
		em = accent_color.rgb * emission_strength * (0.14 + puff * 0.22);
		alpha = primary_color.a * mask;
		rough = 0.90;
	} else {
		// Mode 6: Razor-crisp artisan filigree perimeter frame & corner brackets (ZERO neon bloom haze!)
		float pulse = 0.88 + 0.12 * sin(TIME * 3.8 + dot(UV, flow_dir) * 6.0);
		vec2 d2 = abs(UV - vec2(0.5));
		float edge_d = max(d2.x, d2.y);
		float min_d = min(d2.x, d2.y);
		float thin_line = smoothstep(0.435, 0.462, edge_d) * (1.0 - smoothstep(0.485, 0.498, edge_d));
		float corner_bracket = smoothstep(0.395, 0.445, edge_d) * smoothstep(0.24, 0.30, min_d);
		float frame_k = clamp(thin_line * 0.88 + corner_bracket * 0.95, 0.0, 1.0);
		float subtle_fill = 0.085 * (1.0 - smoothstep(0.36, 0.48, edge_d));
		col = mix(primary_color.rgb, accent_color.rgb, corner_bracket * 0.55);
		// Keep emission below glow_hdr_threshold so tile frames stay razor sharp without blurring!
		em = col * min(emission_strength, 0.95) * pulse * (frame_k * 0.82 + subtle_fill * 0.35);
		alpha = clamp(primary_color.a * (subtle_fill + frame_k * 0.88) * pulse, 0.0, 0.92);
		rough = 0.32;
	}

	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = rough;
	METALLIC = met;
	EMISSION = em;
}
