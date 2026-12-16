shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

// Next-Gen Elemental, Fluid, Volumetric Cloud, Sunbeam God-Ray, Diegetic Arc & Magma Shader
// mode:
//   0 = Recessed Washi-Caustic Water          5 = 3D Volumetric Billowing Cloud (Smoke/Vapor)
//   1 = Faceted Refractive Crystal Ice        6 = Crisp Recessed Tactical Floor Sigils
//   2 = Glossy Obsidian-Amber Lacquer Oil     7 = Volumetric Sunbeam God-Rays / Cascading Waterfall
//   3 = Sculpted Pressed Beeswax Seal         8 = 3D Animated Enemy Intent Trajectory Arc / Rune
//   4 = Layered Curling 3D Flame Tongues      9 = Churning Molten Forge Slag / Magma Conduit

uniform int mode = 0;
uniform sampler2D surface_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_surface_tex = false;
uniform vec4 primary_color : source_color = vec4(0.14, 0.70, 0.88, 0.90);
uniform vec4 accent_color : source_color = vec4(0.78, 0.96, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 8.0) = 0.45;
uniform float flow_speed : hint_range(0.0, 8.0) = 1.1;
uniform vec2 flow_dir = vec2(1.0, 0.0);

varying vec3 v_world_pos;
varying vec3 v_local_n;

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

float fbm2_fast(vec2 p) {
	return vnoise(p) * 0.68 + vnoise(p * 2.09 + vec2(11.3, 7.1)) * 0.32;
}


float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(11.3, 7.1);
		a *= 0.48;
	}
	return v;
}

void vertex() {
	v_local_n = NORMAL;
	vec3 pos = VERTEX;
	vec3 wp = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
	if (mode == 0) {
		float w = sin(TIME * 2.4 + wp.x * 4.5 + wp.z * 3.8) * 0.008;
		pos.y += w;
	} else if (mode == 4) {
		float tip = clamp(1.0 - UV.y, 0.0, 1.0);
		float w = sin(TIME * 7.8 + wp.x * 4.3 + wp.z * 3.9 + UV.y * 5.2);
		pos.x += w * 0.056 * tip;
		pos.z += cos(TIME * 6.4 + wp.z * 4.8 + UV.y * 4.0) * 0.042 * tip;
	} else if (mode == 5) {
		// Organic 3D billowing sphere displacement drifting gently with wind
		float b = sin(TIME * 1.8 + wp.x * 2.4 + wp.y * 3.1 + wp.z * 2.2) * 0.036;
		pos += NORMAL * b;
		pos.x += flow_dir.x * sin(TIME * 1.1 + wp.z * 1.7) * 0.032;
		pos.z += flow_dir.y * cos(TIME * 1.1 + wp.x * 1.7) * 0.032;
	}
	v_world_pos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
	VERTEX = pos;
}

void fragment() {
	vec3 col = primary_color.rgb;
	float alpha = primary_color.a;
	vec3 em = vec3(0.0);
	float rough = 0.35;
	float met = 0.0;
	float spec = 0.5;
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);

	if (mode == 0) {
		// Recessed luminous Washi-caustic cerulean water with dual-scroll caustics & sparkling sky glint
		vec2 wuv = v_world_pos.xz * 0.65 - flow_dir * TIME * flow_speed * 0.10;
		vec2 wuv2 = v_world_pos.xz * 1.25 + vec2(flow_dir.y, -flow_dir.x) * TIME * flow_speed * 0.06;
		float c1 = fbm(wuv * 3.4);
		float c2 = fbm(wuv2 * 3.8 + vec2(3.1, 1.9));
		float caustic = smoothstep(0.56, 0.86, abs(c1 - c2) * 2.4 + c1 * 0.55);
		if (use_surface_tex) {
			vec3 wt = texture(surface_tex, wuv).rgb;
			vec3 wt2 = texture(surface_tex, wuv2).rgb;
			vec3 tex_mix = mix(wt, wt2, 0.36);
			col = mix(primary_color.rgb, tex_mix * mix(vec3(0.75, 0.92, 1.0), primary_color.rgb * 1.5, 0.45), 0.72);
			NORMAL_MAP = texture(surface_normal_tex, wuv).rgb;
			NORMAL_MAP_DEPTH = 0.85;
		} else {
			col = mix(primary_color.rgb, accent_color.rgb, caustic * 0.48);
		}
		float edge_d = max(abs(UV.x - 0.5), abs(UV.y - 0.5));
		float rim_foam = smoothstep(0.42, 0.495, edge_d);
		col = mix(col, accent_color.rgb, caustic * 0.36 + fres * 0.36 + rim_foam * 0.44);
		em = accent_color.rgb * (caustic * 0.24 + rim_foam * 0.16 + emission_strength * 0.16);
		rough = 0.06;
		spec = 0.96;
	} else if (mode == 1) {
		// Multi-faceted refractive glacial crystal ice with deep sapphire veins & crisp frost fractures
		vec2 iuv = v_world_pos.xz * 0.55;
		vec2 iwarp = vec2(fbm(iuv * 2.1), fbm(iuv * 2.1 + vec2(4.7, 2.3)));
		float ridge = 1.0 - abs(fbm((iuv + iwarp * 0.45) * 3.4) - 0.5) * 2.0;
		float crack_vein = pow(clamp(ridge, 0.0, 1.0), 4.5);
		float facet_a = abs(sin(v_world_pos.x * 6.5 + v_world_pos.z * 4.8 + v_world_pos.y * 8.2));
		float depth_m = fbm(v_world_pos.xz * 1.4 + iwarp * 0.6);
		float edge_frost = smoothstep(0.36, 0.495, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
		vec3 deep_ice = mix(primary_color.rgb * 0.55, primary_color.rgb, depth_m);
		col = mix(deep_ice, accent_color.rgb, clamp(fres * 0.54 + crack_vein * 0.58 + facet_a * 0.18 + edge_frost * 0.34, 0.0, 1.0));
		em = mix(primary_color.rgb, accent_color.rgb, 0.65) * (0.14 + fres * 0.34 + crack_vein * 0.38 + edge_frost * 0.22) * emission_strength;
		rough = mix(0.05, 0.24, crack_vein);
		spec = 0.98;
	} else if (mode == 2) {
		// Glossy obsidian-amber lacquer oil slick (organic FBM edge, vivid wet dark sheen!)
		vec2 ouv = v_world_pos.xz * 0.85 + vec2(TIME * 0.04, -TIME * 0.03);
		float swirl = fbm(ouv * 3.2);
		vec2 q = (UV - vec2(0.5)) * 2.0;
		float rad = length(q) + (swirl - 0.5) * 0.30;
		float pool_mask = smoothstep(1.05, 0.66, rad);
		if (pool_mask < 0.02) {
			discard;
		}
		if (use_surface_tex) {
			vec3 ot = texture(surface_tex, ouv).rgb;
			col = mix(primary_color.rgb, ot * 0.42, 0.58);
			NORMAL_MAP = texture(surface_normal_tex, ouv).rgb;
			NORMAL_MAP_DEPTH = 0.95;
		} else {
			vec3 irid = mix(vec3(0.14, 0.08, 0.03), vec3(0.06, 0.18, 0.24), swirl);
			col = mix(primary_color.rgb, irid, fres * 0.65 + swirl * 0.14);
		}
		// Keep pitch-obsidian lacquer truly dark so wet sky IBL specular highlights pop!
		em = accent_color.rgb * fres * 0.10;
		alpha = primary_color.a * pool_mask;
		rough = 0.04;
		met = 0.30;
		spec = 1.0;
	} else if (mode == 3) {
		// Sculpted thick amber beeswax crystalline seal
		float n_wax = fbm(v_world_pos.xz * 4.5);
		float ring = smoothstep(0.28, 0.48, length(UV - vec2(0.5)) + (n_wax - 0.5) * 0.14);
		col = mix(primary_color.rgb, accent_color.rgb, ring * 0.38 + fres * 0.20);
		em = primary_color.rgb * 0.08;
		rough = 0.58;
	} else if (mode == 4) {
		// Layered curling 3D flame tongues (luminous golden-white core -> vivid vermilion curl)
		float grad = clamp(UV.y, 0.0, 1.0);
		float flick = 0.82 + 0.18 * sin(TIME * 12.5 + v_world_pos.x * 5.8 + v_world_pos.z * 4.2);
		float tongue = fbm(vec2(UV.x * 4.0, UV.y * 3.0 - TIME * 2.8));
		float flame_mask = smoothstep(0.05, 0.35, 1.0 - abs(UV.x - 0.5) * 2.0 - (1.0 - grad) * 0.55 + (tongue - 0.5) * 0.32);
		col = mix(accent_color.rgb, primary_color.rgb, smoothstep(0.12, 0.86, 1.0 - grad));
		em = col * emission_strength * flick * (0.85 + 0.55 * grad);
		alpha = primary_color.a * clamp(flame_mask * 1.35, 0.0, 1.0);
		rough = 0.45;
	} else if (mode == 5) {
		// Airy layered translucent volumetric smoke/vapor plumes (ZERO opaque muddy spheres!)
		float w_puff = fbm(v_world_pos.xz * 2.1 + vec2(v_world_pos.y * 1.6) - flow_dir * TIME * 0.22);
		float w_wisps = fbm(v_world_pos.xz * 4.4 - vec2(v_world_pos.y * 2.2) + flow_dir * TIME * 0.16);
		float top_lit = clamp(v_local_n.y * 0.5 + 0.5, 0.0, 1.0);
		// View-angle soft edge dissolution so overlapping spheres blend seamlessly into wispy clouds!
		float view_core = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.75);
		float density = smoothstep(0.14, 0.78, view_core * (0.48 + 0.78 * w_puff) * (0.72 + 0.45 * w_wisps));
		vec3 cool_belly = primary_color.rgb * vec3(0.68, 0.72, 0.84);
		vec3 lit_crest = mix(primary_color.rgb * 1.25, accent_color.rgb, 0.42);
		col = mix(cool_belly, lit_crest, smoothstep(0.20, 0.88, top_lit * 0.72 + w_puff * 0.28));
		em = mix(lit_crest, accent_color.rgb, 0.55) * emission_strength * (0.14 + top_lit * 0.26 + w_wisps * 0.22);
		alpha = primary_color.a * density;
		rough = 0.96;
	} else if (mode == 6) {
		// Razor-crisp recessed artisan filigree floor sigil & corner chevrons (ZERO neon bloom!)
		float pulse = 0.88 + 0.12 * sin(TIME * 3.6 + dot(UV, flow_dir) * 5.0);
		vec2 d2 = abs(UV - vec2(0.5));
		float edge_d = max(d2.x, d2.y);
		float min_d = min(d2.x, d2.y);
		float outer_hair = smoothstep(0.445, 0.466, edge_d) * (1.0 - smoothstep(0.484, 0.496, edge_d));
		float inner_hair = smoothstep(0.395, 0.408, edge_d) * (1.0 - smoothstep(0.418, 0.428, edge_d)) * 0.42;
		float corner_chev = smoothstep(0.385, 0.455, edge_d) * smoothstep(0.26, 0.32, min_d);
		float frame_k = clamp(outer_hair * 0.92 + inner_hair + corner_chev * 0.96, 0.0, 1.0);
		float subtle_fill = 0.065 * (1.0 - smoothstep(0.35, 0.47, edge_d));
		col = mix(primary_color.rgb, accent_color.rgb, corner_chev * 0.62);
		em = col * min(emission_strength, 0.92) * pulse * (frame_k * 0.86 + subtle_fill * 0.30);
		alpha = clamp(primary_color.a * (subtle_fill + frame_k * 0.86) * pulse, 0.0, 0.88);
		rough = 0.28;
	} else if (mode == 7) {
		// Volumetric Sunbeam God-Ray Shafts (flow_speed <= 2.0) OR Cascading 3D Waterfall Sheet (flow_speed > 2.0)
		if (flow_speed > 2.0) {
			// Cascading animated 3D waterfall with foam streaks & sparkling mist!
			vec2 wf_uv = vec2(UV.x * 3.2, UV.y * 2.2 - TIME * flow_speed * 0.58);
			float streaks = fbm(wf_uv * vec2(2.6, 1.1));
			float foam = smoothstep(0.52, 0.86, streaks);
			float top_foam = smoothstep(0.22, 0.0, UV.y) * 0.65;
			float bot_mist = smoothstep(0.76, 1.0, UV.y) * 0.72;
			float side_fade = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
			col = mix(primary_color.rgb, accent_color.rgb, clamp(foam * 0.68 + top_foam + bot_mist + fres * 0.25, 0.0, 1.0));
			em = accent_color.rgb * (foam * 0.28 + bot_mist * 0.35 + emission_strength * 0.18);
			alpha = primary_color.a * side_fade * (0.62 + foam * 0.38);
			rough = 0.12;
			spec = 0.92;
		} else {
			// Slanted cinema volumetric god-ray light shaft with drifting sunlit dust ribbons
			float side_soft = pow(sin(clamp(UV.x, 0.0, 1.0) * 3.14159265), 1.85);
			float vert_fade = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.12, UV.y);
			float ray_bands = 0.62 + 0.38 * sin(UV.x * 16.0 + TIME * 0.45 + v_world_pos.x * 0.9);
			float dust = fbm(vec2(UV.x * 5.0 + TIME * 0.06, UV.y * 3.5 - TIME * 0.08));
			float angle_fade = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))) * 1.45, 0.0, 1.0);
			float beam = side_soft * vert_fade * ray_bands * (0.72 + 0.28 * dust) * angle_fade;
			col = mix(primary_color.rgb, accent_color.rgb, 0.45 + dust * 0.35);
			em = col * emission_strength * (0.85 + 0.35 * dust);
			alpha = primary_color.a * beam;
			rough = 0.95;
		}
	} else if (mode == 8) {
		// Slender gossamer 3D Diegetic Intent Silk Thread & Etched Ground Rune Ring
		float across = abs(UV.y - 0.5) * 2.0;
		float end_taper = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.88, UV.x);
		float core = pow(clamp(1.0 - across, 0.0, 1.0), 1.65);
		float chev_phase = fract(UV.x * 5.0 - TIME * flow_speed * 0.85 - across * 0.28);
		float chev = smoothstep(0.62, 0.88, chev_phase) * smoothstep(1.0, 0.92, chev_phase);
		float pulse = 0.86 + 0.14 * sin(TIME * 3.8 + UV.x * 7.0);
		col = mix(primary_color.rgb, accent_color.rgb, clamp(chev * 0.82 + core * 0.35, 0.0, 1.0));
		em = col * emission_strength * (0.55 + chev * 0.75) * pulse;
		alpha = primary_color.a * core * end_taper * (0.62 + chev * 0.38);
		rough = 0.24;
	} else {
		// Mode 9: Domain-Warped Tectonic Volcanic Basalt Crust + Branching Incandescent Magma Rivers (60fps fast-path!)
		vec2 muv = v_world_pos.xz * 0.42 - flow_dir * TIME * flow_speed * 0.06;
		vec2 warp1 = vec2(fbm2_fast(muv * 1.55 + vec2(1.7, 9.2)), fbm2_fast(muv * 1.55 + vec2(8.3, 2.8)));
		vec2 wuv = muv + warp1 * 0.88;
		// Ridged tectonic magma fissures separating broad cooled volcanic crust plates (ZERO polka-dot blobs!)
		float r1 = 1.0 - abs(fbm2_fast(wuv * 1.95) - 0.5) * 2.0;
		float r2 = 1.0 - abs(vnoise(wuv * 3.85 + vec2(3.4, -2.1)) - 0.5) * 2.0;
		float river = pow(clamp(r1, 0.0, 1.0), 3.6);
		float branch = pow(clamp(r2, 0.0, 1.0), 4.8) * 0.72;
		float molten = clamp(river + branch, 0.0, 1.0);
		float hot = smoothstep(0.54, 0.92, molten);
		float ember_glow = smoothstep(0.18, 0.65, molten);
		float flick = 0.90 + 0.10 * sin(TIME * 2.8 + warp1.x * 6.0);
		float crust_n = vnoise(v_world_pos.xz * 3.8);
		vec3 basalt_crust = mix(vec3(0.055, 0.038, 0.045), vec3(0.14, 0.08, 0.07), crust_n);
		vec3 lava_col = mix(primary_color.rgb, accent_color.rgb, hot * 0.80);
		col = mix(basalt_crust, lava_col, ember_glow);
		em = mix(primary_color.rgb * 0.85, accent_color.rgb, hot * 0.75) * min(emission_strength, 1.55) * (ember_glow * 0.65 + hot * 0.55) * flick;
		alpha = primary_color.a;
		rough = mix(0.88, 0.18, ember_glow);
	}

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
	ROUGHNESS = rough;
	METALLIC = met;
	SPECULAR = spec;
	EMISSION = em;
}
