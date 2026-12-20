shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Next-Gen Forward+ PBR Hand-Carved Flagstone Masonry, Ashlar Courses, Timber, Brushed Brass & Velvet Shader
// Triplanar Albedo + Normal + Roughness PBR, procedural chiseled flagstone joints & recessed stone borders,
// ashlar vertical block courses, hairline stone fractures, per-tile mineral craft diversity & banner sway.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_albedo_tex = false;
uniform bool use_normal_tex = false;
uniform bool use_roughness_tex = false;
uniform float tex_scale : hint_range(0.05, 8.0) = 0.48;
uniform float normal_depth : hint_range(0.0, 2.5) = 1.05;
uniform float tex_blend : hint_range(0.0, 1.0) = 0.88;
uniform float roughness_map_strength : hint_range(0.0, 1.0) = 0.72;

uniform vec4 base_color : source_color = vec4(0.92, 0.89, 0.82, 1.0);
uniform vec4 edge_color : source_color = vec4(0.76, 0.70, 0.60, 1.0);
uniform float grain_strength : hint_range(0.0, 0.20) = 0.036;
uniform float grain_scale : hint_range(2.0, 60.0) = 28.0;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.84;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float bevel_highlight : hint_range(0.0, 0.5) = 0.13;
uniform float edge_wear : hint_range(0.0, 0.4) = 0.15;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.44;
uniform float tile_variation : hint_range(0.0, 0.25) = 0.0;
uniform float mortar_ao : hint_range(0.0, 0.75) = 0.0;
uniform float world_vignette : hint_range(0.0, 0.95) = 0.0;
uniform vec2 vignette_center = vec2(4.0, 4.0);
uniform float vignette_radius : hint_range(2.0, 40.0) = 13.0;
uniform float banner_sway : hint_range(0.0, 0.35) = 0.0;
uniform vec2 banner_wind = vec2(1.0, 0.2);
uniform float frost_continuous_mode : hint_range(0.0, 1.0) = 0.0;
uniform vec4 backlight_tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float backlight_strength : hint_range(0.0, 1.0) = 0.0;

uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 8.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = value_noise(p) * 0.68;
	v += value_noise(p * 2.13 + vec2(7.3, 13.1)) * 0.32;
	return v;
}

vec2 triplanar_uv(vec3 wp, vec3 wn) {
	vec3 an = abs(wn);
	if (an.y >= an.x && an.y >= an.z) {
		return wp.xz;
	}
	return (an.x > an.z) ? wp.zy : wp.xy;
}

void vertex() {
	vec3 pos = VERTEX;
	if (banner_sway > 0.001) {
		float hang = clamp(0.5 - pos.y, 0.0, 1.0);
		float phase = TIME * 2.4 + pos.y * 4.2 + MODEL_MATRIX[3].x * 1.3 + MODEL_MATRIX[3].z * 1.1;
		float wave = sin(phase) * 0.72 + sin(phase * 1.85 + pos.x * 5.0) * 0.28;
		float disp = wave * banner_sway * hang * hang;
		pos.x += banner_wind.x * disp;
		pos.z += banner_wind.y * disp + sin(phase * 0.9) * banner_sway * 0.35 * hang;
	}
	v_local_pos = pos;
	v_world_pos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX = pos;
}

void fragment() {
	vec2 wp_uv = triplanar_uv(v_world_pos, v_world_normal);
	vec2 tile_id = floor(v_world_pos.xz);
	float t_h1 = hash21(tile_id + vec2(3.1, 7.7));
	float t_h2 = hash21(tile_id + vec2(19.3, 41.9));
	float t_h3 = hash21(tile_id + vec2(53.7, 11.3));

	vec2 uv_jitter = (tile_variation > 0.001) ? vec2(t_h1 * 0.73, t_h2 * 0.61) : vec2(0.0);
	vec2 tuv = wp_uv * tex_scale + uv_jitter;

	float abs_ny = abs(v_world_normal.y);
	float is_side = 1.0 - smoothstep(0.55, 0.90, abs_ny);
	float is_bevel = smoothstep(0.16, 0.56, abs_ny) * (1.0 - smoothstep(0.74, 0.96, abs_ny));

	float n_fine = value_noise(wp_uv * grain_scale) - 0.5;
	float n_broad = fbm2(wp_uv * (grain_scale * 0.16)) - 0.5;
	float micro = n_fine * 0.55 + n_broad * 0.45;

	vec3 col = mix(base_color.rgb, edge_color.rgb, is_side * ((frost_continuous_mode >= 0.5) ? 0.72 : 0.78));
	if (use_albedo_tex) {
		vec3 tex_c = texture(albedo_tex, tuv).rgb;
		vec3 blended = tex_c * mix(vec3(1.0), base_color.rgb * 1.12, 0.70);
		col = mix(col, mix(blended, blended * 0.66, is_side * 0.80), tex_blend);
	}
	col *= COLOR.rgb;

	// Per-tile handcrafted mineral craft variation + subtle weathering patina
	if (tile_variation > 0.001) {
		float val_shift = (t_h1 - 0.5) * 2.0 * tile_variation;
		vec3 temp_shift = mix(vec3(0.95, 0.98, 1.05), vec3(1.05, 0.98, 0.94), t_h2);
		float stain = smoothstep(0.52, 0.85, fbm2(v_world_pos.xz * 2.3 + vec2(t_h3 * 9.0)));
		col = col * mix(vec3(1.0), temp_shift, tile_variation * 5.2) + vec3(val_shift * 0.78);
		col *= mix(1.0, 0.88, stain * tile_variation * 3.2);
	}

	col += vec3(micro * grain_strength);

	// Hand-Carved Sculptural Flagstone Paver Seams, Inset Border Grooves, Fractures & Ashlar Side Courses!
	float seam_ao = 1.0;
	float groove_lip = 0.0;
	float carved_rough_boost = 0.0;
	if (mortar_ao > 0.001 && frost_continuous_mode < 0.5) {
		vec2 ft = fract(v_world_pos.xz);
		vec2 f_tile = abs(ft - vec2(0.5));
		float border_d = max(f_tile.x, f_tile.y);
		// Outer tile mortar seam
		float outer_g = smoothstep(0.435, 0.495, border_d);
		// Recessed hand-carved inner border frame groove on tile top
		float inset_dist = abs(border_d - 0.365);
		float inset_g = (1.0 - smoothstep(0.008, 0.024, inset_dist)) * (1.0 - is_side);
		float inset_lip = (1.0 - smoothstep(0.018, 0.036, abs(border_d - 0.348))) * (1.0 - is_side);

		// Deterministic per-tile asymmetrical fitted flagstone sub-joint (breaks cube monotony!)
		float split_a = 0.34 + t_h1 * 0.32;
		float split_b = 0.34 + t_h2 * 0.32;
		float jitter_w = (value_noise(v_world_pos.xz * 12.0) - 0.5) * 0.022;
		float joint1 = 1.0 - smoothstep(0.006, 0.020, abs((t_h3 > 0.5 ? ft.x : ft.y) - split_a + jitter_w));
		float half_mask = (t_h3 > 0.5) ? step(split_a, ft.x) : step(split_a, ft.y);
		float joint2 = (1.0 - smoothstep(0.006, 0.020, abs((t_h3 > 0.5 ? ft.y : ft.x) - split_b + jitter_w))) * half_mask;
		float inside_frame = step(border_d, 0.365) * (1.0 - is_side);
		float paver_g = clamp((joint1 + joint2) * inside_frame, 0.0, 1.0);
		// Subtle tonal difference between individual cut flagstones inside the same tile!
		float sub_shade = (half_mask * 0.6 + step(split_b, (t_h3 > 0.5 ? ft.y : ft.x)) * half_mask * 0.4) * inside_frame;
		col *= mix(1.0, 0.94 + t_h2 * 0.08, sub_shade * 0.85);

		// Hairline weathered stone fracture / crystalline frost vein
		float vein_n = abs(fbm2(v_world_pos.xz * 5.2 + vec2(t_h1 * 13.0)) - 0.5);
		float crack = (1.0 - smoothstep(0.006, 0.022, vein_n)) * step(0.45, t_h3) * (1.0 - is_side) * 0.55;

		float top_carve = clamp(outer_g * 0.95 + inset_g * 0.72 + paver_g * 0.82 + crack, 0.0, 1.0);
		seam_ao = 1.0 - top_carve * mortar_ao;
		col = mix(col, edge_color.rgb * 0.52, clamp(inset_g * 0.45 + paver_g * 0.55 + crack * 0.40, 0.0, 0.75) * mortar_ao * 1.4);
		groove_lip = (inset_lip * 0.65 + (1.0 - smoothstep(0.014, 0.032, abs((t_h3 > 0.5 ? ft.x : ft.y) - (split_a - 0.016)))) * inside_frame * 0.55);
		carved_rough_boost = top_carve * 0.22;
	}

	float wear_mask = clamp(is_bevel * (0.68 + 0.32 * value_noise(wp_uv * 9.5)) + groove_lip * 0.42, 0.0, 1.0);
	col += mix(vec3(0.045, 0.042, 0.038), vec3(0.18, 0.15, 0.10), metallic_val) * wear_mask * (bevel_highlight * 5.4 + edge_wear * 2.4);

	// Sculpted multi-course ashlar stone block masonry along vertical block faces (skipped on Frost alabaster!)
	if (is_side > 0.35 && metallic_val < 0.25 && frost_continuous_mode < 0.5) {
		float course_y = v_world_pos.y * 4.4;
		float row_idx = floor(course_y);
		float fy = fract(course_y);
		float h_mortar = 1.0 - smoothstep(0.03, 0.11, min(fy, 1.0 - fy));
		float side_coord = (abs(v_world_normal.x) > abs(v_world_normal.z)) ? v_world_pos.z : v_world_pos.x;
		float fx = fract(side_coord * 1.85 + row_idx * 0.47);
		float v_mortar = 1.0 - smoothstep(0.025, 0.085, min(fx, 1.0 - fx));
		float block_h = hash21(vec2(floor(side_coord * 1.85 + row_idx * 0.47), row_idx));
		float ashlar_g = clamp(h_mortar + v_mortar * 0.85, 0.0, 1.0);
		col *= mix(0.92 + block_h * 0.14, 0.58, ashlar_g * is_side * 0.82);
		seam_ao *= mix(1.0, 0.68, ashlar_g * is_side);
	} else if (is_side > 0.35 && frost_continuous_mode >= 0.5) {
		// Clean cool glacier-blue cardstock ply risers with faint single bevel seam
		float ply_line = 1.0 - smoothstep(0.015, 0.06, abs(fract(v_world_pos.y * 2.0) - 0.5));
		col = mix(col, edge_color.rgb * 0.94, is_side * 0.52);
		col += vec3(0.04, 0.05, 0.06) * ply_line * is_side;
	}

	float base_ao = 1.0 - ao_strength * smoothstep(0.45, -0.85, v_world_pos.y) * (0.35 + is_side * 0.65);

	if (world_vignette > 0.001) {
		float d_ctr = length(v_world_pos.xz - vignette_center);
		float vig = smoothstep(vignette_radius * 0.42, vignette_radius * 1.35, d_ctr);
		col = mix(col, col * vec3(0.38, 0.42, 0.52), vig * world_vignette);
	}

	float rough = roughness_val;
	if (use_roughness_tex) {
		float r_sample = texture(roughness_tex, tuv).r;
		rough = mix(roughness_val, clamp(r_sample * 1.04, 0.08, 0.96), roughness_map_strength);
	}
	rough = clamp(rough + micro * 0.09 + carved_rough_boost - wear_mask * (0.18 + edge_wear * 0.45), 0.06, 0.96);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	AO = clamp(base_ao * seam_ao, 0.30, 1.0);
	ROUGHNESS = rough;
	METALLIC = metallic_val;
	SPECULAR = mix(0.46, 0.86, metallic_val) + wear_mask * 0.14;
	RIM = (1.0 - metallic_val) * 0.14;
	RIM_TINT = 0.55;
	EMISSION = emission_color.rgb * emission_strength;
	BACKLIGHT = backlight_tint.rgb * backlight_strength;

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, tuv).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
}
