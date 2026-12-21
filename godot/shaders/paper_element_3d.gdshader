shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx;

// High-Performance Zero-Flicker Elemental, Fluid, Cloud, Cascade & Magma Shader
// mode:
//   0 = Single-Pass Recessed Luminous Caustic Water  5 = Airy Layered Volumetric Cloud (Smoke/Vapor)
//   1 = Faceted Refractive Glacial Crystal Ice       6 = Crisp Recessed Tactical Floor Filigree Sigil
//   2 = Glossy Obsidian-Amber Lacquer Oil            7 = Cascading 3D Aqueduct Waterfall Sheet
//   3 = Sculpted Pressed Beeswax Seal                8 = 3D Silky Enemy Intent Trajectory Arc / Rune
//   4 = Smooth Curling Layered 3D Flame Ribbons      9 = Tectonic Volcanic Basalt & Molten Magma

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

float fbm2(vec2 p) {
	return vnoise(p) * 0.68 + vnoise(p * 2.09 + vec2(11.3, 7.1)) * 0.32;
}

void vertex() {
	v_local_n = NORMAL;
	vec3 pos = VERTEX;
	vec3 wp = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
	if (mode == 0) {
		pos.y += sin(TIME * 1.8 + wp.x * 3.8 + wp.z * 3.2) * 0.005;
	} else if (mode == 4) {
		float tip = clamp(1.0 - UV.y, 0.0, 1.0);
		pos.x += sin(TIME * 4.4 + wp.x * 3.6 + wp.z * 3.2 + UV.y * 4.5) * 0.042 * tip;
		pos.z += cos(TIME * 3.8 + wp.z * 4.0 + UV.y * 3.6) * 0.032 * tip;
	} else if (mode == 5) {
		pos += NORMAL * (sin(TIME * 1.4 + wp.x * 2.2 + wp.y * 2.8 + wp.z * 2.0) * 0.028);
		pos.x += flow_dir.x * sin(TIME * 0.9 + wp.z * 1.5) * 0.024;
		pos.z += flow_dir.y * cos(TIME * 0.9 + wp.x * 1.5) * 0.024;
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
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.3);

	if (mode == 0) {
		// Single-pass dual-depth turquoise aqueduct water (zero coplanar Z-fighting!)
		vec2 wuv = v_world_pos.xz * 0.62 - flow_dir * TIME * flow_speed * 0.075;
		vec2 wuv2 = v_world_pos.xz * 1.18 + vec2(flow_dir.y, -flow_dir.x) * TIME * flow_speed * 0.045;
		float c1 = fbm2(wuv * 3.1);
		float c2 = fbm2(wuv2 * 3.4 + vec2(3.1, 1.9));
		float caustic = smoothstep(0.54, 0.84, abs(c1 - c2) * 2.2 + c1 * 0.52);
		float depth_grad = fbm2(v_world_pos.xz * 1.3 + vec2(c1 * 0.4));
		vec3 deep_water = mix(primary_color.rgb * 0.68, primary_color.rgb * 1.14, depth_grad);
		if (use_surface_tex) {
			vec3 wt = texture(surface_tex, wuv).rgb;
			col = mix(deep_water, wt * mix(vec3(0.76, 0.94, 1.0), primary_color.rgb * 1.45, 0.45), 0.52);
			NORMAL_MAP = texture(surface_normal_tex, wuv).rgb;
			NORMAL_MAP_DEPTH = 0.62;
		} else {
			col = deep_water;
		}
		float edge_d = max(abs(UV.x - 0.5), abs(UV.y - 0.5));
		float rim_foam = smoothstep(0.41, 0.495, edge_d);
		col = mix(col, accent_color.rgb, clamp(caustic * 0.38 + fres * 0.34 + rim_foam * 0.42, 0.0, 0.95));
		em = accent_color.rgb * (caustic * 0.22 + rim_foam * 0.14 + emission_strength * 0.18);
		rough = 0.07;
		spec = 0.94;
	} else if (mode == 1) {
		// Faceted refractive glacial crystal ice matching anchor_biome_frost.jpg
		vec2 iuv = v_world_pos.xz * 0.58;
		vec2 iwarp = vec2(fbm2(iuv * 2.0), fbm2(iuv * 2.0 + vec2(4.7, 2.3)));
		float ridge = 1.0 - abs(fbm2((iuv + iwarp * 0.42) * 3.2) - 0.5) * 2.0;
		float crack_vein = pow(clamp(ridge, 0.0, 1.0), 4.0);
		float facet_a = abs(sin(v_world_pos.x * 5.8 + v_world_pos.z * 4.4 + v_world_pos.y * 7.2));
		float depth_m = fbm2(v_world_pos.xz * 1.35 + iwarp * 0.55);
		float edge_frost = smoothstep(0.36, 0.495, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
		vec3 deep_ice = mix(primary_color.rgb * 0.56, primary_color.rgb * 1.08, depth_m);
		col = mix(deep_ice, accent_color.rgb, clamp(fres * 0.52 + crack_vein * 0.55 + facet_a * 0.16 + edge_frost * 0.34, 0.0, 1.0));
		em = mix(primary_color.rgb, accent_color.rgb, 0.60) * (0.16 + fres * 0.30 + crack_vein * 0.34 + edge_frost * 0.20) * emission_strength;
		rough = mix(0.06, 0.22, crack_vein);
		spec = 0.96;
	} else if (mode == 2) {
		// Glossy obsidian-amber lacquer oil slick
		vec2 ouv = v_world_pos.xz * 0.82 + vec2(TIME * 0.025, -TIME * 0.020);
		float swirl = fbm2(ouv * 3.0);
		vec2 q = (UV - vec2(0.5)) * 2.0;
		float rad = length(q) + (swirl - 0.5) * 0.28;
		float pool_mask = smoothstep(1.04, 0.66, rad);
		if (pool_mask < 0.02) {
			discard;
		}
		if (use_surface_tex) {
			vec3 ot = texture(surface_tex, ouv).rgb;
			col = mix(primary_color.rgb, ot * 0.42, 0.55);
			NORMAL_MAP = texture(surface_normal_tex, ouv).rgb;
			NORMAL_MAP_DEPTH = 0.85;
		} else {
			vec3 irid = mix(vec3(0.14, 0.08, 0.03), vec3(0.06, 0.18, 0.24), swirl);
			col = mix(primary_color.rgb, irid, fres * 0.62 + swirl * 0.14);
		}
		em = accent_color.rgb * fres * 0.10;
		alpha = primary_color.a * pool_mask;
		rough = 0.05;
		met = 0.28;
		spec = 1.0;
	} else if (mode == 3) {
		// Sculpted thick amber beeswax crystalline seal
		float n_wax = fbm2(v_world_pos.xz * 4.2);
		float ring = smoothstep(0.28, 0.48, length(UV - vec2(0.5)) + (n_wax - 0.5) * 0.14);
		col = mix(primary_color.rgb, accent_color.rgb, ring * 0.38 + fres * 0.20);
		em = primary_color.rgb * 0.08;
		rough = 0.56;
	} else if (mode == 4) {
		// Smooth luminous layered 3D flame ribbons (zero frantic strobe!)
		float grad = clamp(UV.y, 0.0, 1.0);
		float flick = 0.90 + 0.10 * sin(TIME * 4.2 + v_world_pos.x * 4.5 + v_world_pos.z * 3.6);
		float tongue = fbm2(vec2(UV.x * 3.6, UV.y * 2.8 - TIME * 1.9));
		float flame_mask = smoothstep(0.06, 0.36, 1.0 - abs(UV.x - 0.5) * 2.0 - (1.0 - grad) * 0.54 + (tongue - 0.5) * 0.30);
		col = mix(accent_color.rgb, primary_color.rgb, smoothstep(0.12, 0.86, 1.0 - grad));
		em = col * emission_strength * flick * (0.82 + 0.48 * grad);
		alpha = primary_color.a * clamp(flame_mask * 1.32, 0.0, 1.0);
		rough = 0.45;
	} else if (mode == 5) {
		// Airy poetic translucent vapor/smoke plumes (zero muddy balls!)
		float w_puff = fbm2(v_world_pos.xz * 1.9 + vec2(v_world_pos.y * 1.4) - flow_dir * TIME * 0.18);
		float top_lit = clamp(v_local_n.y * 0.5 + 0.5, 0.0, 1.0);
		float view_core = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.85);
		float density = smoothstep(0.16, 0.78, view_core * (0.52 + 0.74 * w_puff));
		vec3 cool_belly = primary_color.rgb * vec3(0.76, 0.80, 0.90);
		vec3 lit_crest = mix(primary_color.rgb * 1.24, accent_color.rgb, 0.46);
		col = mix(cool_belly, lit_crest, smoothstep(0.20, 0.88, top_lit * 0.72 + w_puff * 0.28));
		em = mix(lit_crest, accent_color.rgb, 0.55) * emission_strength * (0.14 + top_lit * 0.24);
		alpha = primary_color.a * density;
		rough = 0.96;
	} else if (mode == 6) {
		// Razor-crisp recessed artisan filigree floor sigil
		float pulse = 0.92 + 0.08 * sin(TIME * 2.6 + dot(UV, flow_dir) * 4.0);
		vec2 d2 = abs(UV - vec2(0.5));
		float edge_d = max(d2.x, d2.y);
		float min_d = min(d2.x, d2.y);
		float outer_hair = smoothstep(0.445, 0.466, edge_d) * (1.0 - smoothstep(0.484, 0.496, edge_d));
		float inner_hair = smoothstep(0.395, 0.408, edge_d) * (1.0 - smoothstep(0.418, 0.428, edge_d)) * 0.42;
		float corner_chev = smoothstep(0.385, 0.455, edge_d) * smoothstep(0.26, 0.32, min_d);
		float frame_k = clamp(outer_hair * 0.92 + inner_hair + corner_chev * 0.96, 0.0, 1.0);
		float subtle_fill = 0.075 * (1.0 - smoothstep(0.35, 0.47, edge_d));
		col = mix(primary_color.rgb, accent_color.rgb, corner_chev * 0.62);
		em = col * min(emission_strength, 0.90) * pulse * (frame_k * 0.84 + subtle_fill * 0.30);
		alpha = clamp(primary_color.a * (subtle_fill + frame_k * 0.86) * pulse, 0.0, 0.88);
		rough = 0.28;
	} else if (mode == 7) {
		// Cascading silky 3D aqueduct waterfall sheet
		vec2 wf_uv = vec2(UV.x * 3.0, UV.y * 2.0 - TIME * flow_speed * 0.46);
		float streaks = fbm2(wf_uv * vec2(2.4, 1.1));
		float foam = smoothstep(0.50, 0.84, streaks);
		float top_foam = smoothstep(0.20, 0.0, UV.y) * 0.62;
		float bot_mist = smoothstep(0.74, 1.0, UV.y) * 0.72;
		float side_fade = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
		col = mix(primary_color.rgb, accent_color.rgb, clamp(foam * 0.66 + top_foam + bot_mist + fres * 0.24, 0.0, 1.0));
		em = accent_color.rgb * (foam * 0.24 + bot_mist * 0.32 + emission_strength * 0.16);
		alpha = primary_color.a * side_fade * (0.64 + foam * 0.36);
		rough = 0.12;
		spec = 0.92;
	} else if (mode == 8) {
		// Slender gossamer 3D Diegetic Intent Silk Thread & Etched Ground Rune Ring
		float across = abs(UV.y - 0.5) * 2.0;
		float end_taper = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.88, UV.x);
		float core = pow(clamp(1.0 - across, 0.0, 1.0), 1.65);
		float chev_phase = fract(UV.x * 5.0 - TIME * flow_speed * 0.68 - across * 0.28);
		float chev = smoothstep(0.62, 0.88, chev_phase) * smoothstep(1.0, 0.92, chev_phase);
		float pulse = 0.92 + 0.08 * sin(TIME * 2.8 + UV.x * 6.0);
		col = mix(primary_color.rgb, accent_color.rgb, clamp(chev * 0.80 + core * 0.35, 0.0, 1.0));
		em = col * emission_strength * (0.55 + chev * 0.70) * pulse;
		alpha = primary_color.a * core * end_taper * (0.64 + chev * 0.36);
		rough = 0.24;
	} else {
		// Mode 9: Tectonic Volcanic Basalt Crust + Incandescent Molten Magma Rivers
		vec2 muv = v_world_pos.xz * 0.44 - flow_dir * TIME * flow_speed * 0.045;
		vec2 warp1 = vec2(fbm2(muv * 1.55 + vec2(1.7, 9.2)), fbm2(muv * 1.55 + vec2(8.3, 2.8)));
		vec2 wuv = muv + warp1 * 0.85;
		float r1 = 1.0 - abs(fbm2(wuv * 1.95) - 0.5) * 2.0;
		float r2 = 1.0 - abs(vnoise(wuv * 3.85 + vec2(3.4, -2.1)) - 0.5) * 2.0;
		float molten = clamp(pow(clamp(r1, 0.0, 1.0), 3.4) + pow(clamp(r2, 0.0, 1.0), 4.6) * 0.70, 0.0, 1.0);
		float hot = smoothstep(0.52, 0.90, molten);
		float ember_glow = smoothstep(0.16, 0.64, molten);
		float flick = 0.94 + 0.06 * sin(TIME * 2.0 + warp1.x * 5.0);
		vec3 basalt_crust = mix(vec3(0.06, 0.045, 0.055), vec3(0.15, 0.09, 0.08), vnoise(v_world_pos.xz * 3.6));
		vec3 lava_col = mix(primary_color.rgb, accent_color.rgb, hot * 0.82);
		col = mix(basalt_crust, lava_col, ember_glow);
		em = mix(primary_color.rgb * 0.88, accent_color.rgb, hot * 0.78) * min(emission_strength, 1.65) * (ember_glow * 0.68 + hot * 0.56) * flick;
		alpha = primary_color.a;
		rough = mix(0.86, 0.18, ember_glow);
	}

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
	ROUGHNESS = rough;
	METALLIC = met;
	SPECULAR = spec;
	EMISSION = em;
}
