shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// High-Performance Forward+ PBR Hand-Carved Architectural Stone, Japanese Cotton Cardstock,
// Timber, Brushed Champagne-Brass & Velvet Shader (Zero Temporal Shimmer).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_albedo_tex = false;
uniform bool use_normal_tex = false;
uniform bool use_roughness_tex = false;
uniform float tex_scale : hint_range(0.05, 8.0) = 0.48;
uniform float normal_depth : hint_range(0.0, 2.5) = 0.92;
uniform float tex_blend : hint_range(0.0, 1.0) = 0.85;
uniform float roughness_map_strength : hint_range(0.0, 1.0) = 0.70;

uniform vec4 base_color : source_color = vec4(0.92, 0.89, 0.82, 1.0);
uniform vec4 edge_color : source_color = vec4(0.72, 0.67, 0.58, 1.0);
uniform float grain_strength : hint_range(0.0, 0.16) = 0.024;
uniform float grain_scale : hint_range(2.0, 48.0) = 22.0;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.82;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float bevel_highlight : hint_range(0.0, 0.5) = 0.14;
uniform float edge_wear : hint_range(0.0, 0.4) = 0.12;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.36;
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

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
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
		float phase = TIME * 1.8 + pos.y * 3.8 + MODEL_MATRIX[3].x * 1.2 + MODEL_MATRIX[3].z * 1.0;
		float wave = sin(phase) * 0.75 + sin(phase * 1.6 + pos.x * 4.0) * 0.25;
		float disp = wave * banner_sway * hang * hang;
		pos.x += banner_wind.x * disp;
		pos.z += banner_wind.y * disp;
	}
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

	vec2 uv_jitter = (tile_variation > 0.001) ? vec2(t_h1 * 0.67, t_h2 * 0.59) : vec2(0.0);
	vec2 tuv = wp_uv * tex_scale + uv_jitter;

	float abs_ny = abs(v_world_normal.y);
	float is_side = 1.0 - smoothstep(0.56, 0.90, abs_ny);
	float is_bevel = smoothstep(0.18, 0.58, abs_ny) * (1.0 - smoothstep(0.76, 0.96, abs_ny));

	// Fast 2-tap cotton-paper & mineral micro-grain (zero shimmer)
	float n_fine = value_noise(wp_uv * grain_scale) - 0.5;
	float n_broad = value_noise(wp_uv * (grain_scale * 0.18)) - 0.5;
	float micro = n_fine * 0.52 + n_broad * 0.48;

	vec3 col = mix(base_color.rgb, edge_color.rgb, is_side * ((frost_continuous_mode >= 0.5) ? 0.64 : 0.72));
	if (use_albedo_tex) {
		vec3 tex_c = texture(albedo_tex, tuv).rgb;
		vec3 blended = tex_c * mix(vec3(1.0), base_color.rgb * 1.10, 0.68);
		col = mix(col, mix(blended, blended * 0.72, is_side * 0.76), tex_blend);
	}
	col *= COLOR.rgb;

	// Subtle per-tile artisan stone tonal variation (never noisy or muddy)
	if (tile_variation > 0.001) {
		float val_shift = (t_h1 - 0.5) * 1.8 * tile_variation;
		vec3 temp_shift = mix(vec3(0.96, 0.985, 1.04), vec3(1.04, 0.985, 0.95), t_h2);
		col = col * mix(vec3(1.0), temp_shift, tile_variation * 4.2) + vec3(val_shift * 0.70);
	}

	col += vec3(micro * grain_strength);

	// Refined Architectural Flagstone Bevel Seams & Subtle Chiseled Inset Border
	float seam_ao = 1.0;
	float groove_lip = 0.0;
	float carved_rough_boost = 0.0;
	if (mortar_ao > 0.001 && frost_continuous_mode < 0.5) {
		vec2 ft = fract(v_world_pos.xz);
		vec2 f_tile = abs(ft - vec2(0.5));
		float border_d = max(f_tile.x, f_tile.y);
		float outer_g = smoothstep(0.455, 0.496, border_d);
		float inset_dist = abs(border_d - 0.385);
		float inset_g = (1.0 - smoothstep(0.007, 0.020, inset_dist)) * (1.0 - is_side);
		float inset_lip = (1.0 - smoothstep(0.015, 0.032, abs(border_d - 0.368))) * (1.0 - is_side);

		// Subtle single fitted ashlar slab joint on select tiles for authentic architectural craft
		float split_a = 0.36 + t_h1 * 0.28;
		float joint1 = (1.0 - smoothstep(0.005, 0.016, abs((t_h3 > 0.5 ? ft.x : ft.y) - split_a))) * step(0.42, t_h2);
		float inside_frame = step(border_d, 0.382) * (1.0 - is_side);
		float paver_g = joint1 * inside_frame * 0.72;

		float top_carve = clamp(outer_g * 0.85 + inset_g * 0.58 + paver_g, 0.0, 1.0);
		seam_ao = 1.0 - top_carve * mortar_ao;
		col = mix(col, edge_color.rgb * 0.62, clamp(inset_g * 0.35 + paver_g * 0.42, 0.0, 0.55) * mortar_ao * 1.25);
		groove_lip = inset_lip * 0.55;
		carved_rough_boost = top_carve * 0.16;
	}

	float wear_mask = clamp(is_bevel * (0.72 + 0.28 * n_broad) + groove_lip * 0.40, 0.0, 1.0);
	col += mix(vec3(0.042, 0.040, 0.036), vec3(0.16, 0.14, 0.09), metallic_val) * wear_mask * (bevel_highlight * 4.8 + edge_wear * 2.0);

	// Clean multi-course ashlar cliff blocks on vertical risers (calm layered cardstock ply on Frost!)
	if (is_side > 0.35 && metallic_val < 0.25 && frost_continuous_mode < 0.5) {
		float course_y = v_world_pos.y * 4.0;
		float row_idx = floor(course_y);
		float fy = fract(course_y);
		float h_mortar = 1.0 - smoothstep(0.025, 0.095, min(fy, 1.0 - fy));
		float side_coord = (abs(v_world_normal.x) > abs(v_world_normal.z)) ? v_world_pos.z : v_world_pos.x;
		float fx = fract(side_coord * 1.65 + row_idx * 0.47);
		float v_mortar = 1.0 - smoothstep(0.022, 0.075, min(fx, 1.0 - fx));
		float block_h = hash21(vec2(floor(side_coord * 1.65 + row_idx * 0.47), row_idx));
		float ashlar_g = clamp(h_mortar + v_mortar * 0.80, 0.0, 1.0);
		col *= mix(0.94 + block_h * 0.10, 0.66, ashlar_g * is_side * 0.72);
		seam_ao *= mix(1.0, 0.74, ashlar_g * is_side);
	} else if (is_side > 0.35 && frost_continuous_mode >= 0.5) {
		float ply_line = 1.0 - smoothstep(0.015, 0.055, abs(fract(v_world_pos.y * 2.0) - 0.5));
		col = mix(col, edge_color.rgb * 0.92, is_side * 0.50);
		col += vec3(0.035, 0.045, 0.06) * ply_line * is_side;
	}

	float base_ao = 1.0 - ao_strength * smoothstep(0.40, -0.92, v_world_pos.y) * (0.30 + is_side * 0.70);

	if (world_vignette > 0.001) {
		float d_ctr = length(v_world_pos.xz - vignette_center);
		float vig = smoothstep(vignette_radius * 0.44, vignette_radius * 1.38, d_ctr);
		col = mix(col, col * vec3(0.68, 0.71, 0.78), vig * world_vignette);
	}

	float rough = roughness_val;
	if (use_roughness_tex) {
		float r_sample = texture(roughness_tex, tuv).r;
		rough = mix(roughness_val, clamp(r_sample * 1.04, 0.08, 0.96), roughness_map_strength);
	}
	rough = clamp(rough + micro * 0.07 + carved_rough_boost - wear_mask * (0.16 + edge_wear * 0.38), 0.06, 0.96);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	AO = clamp(base_ao * seam_ao, 0.38, 1.0);
	ROUGHNESS = rough;
	METALLIC = metallic_val;
	SPECULAR = mix(0.45, 0.86, metallic_val) + wear_mask * 0.12;
	RIM = (1.0 - metallic_val) * 0.12;
	RIM_TINT = 0.55;
	EMISSION = emission_color.rgb * emission_strength;
	BACKLIGHT = backlight_tint.rgb * backlight_strength;

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, tuv).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
}
