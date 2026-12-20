shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_schlick_ggx;

// Next-Gen 2.5D Depth-Relieved Japanese Papercraft Figurine Shader
// Features 2.5D parallax occlusion depth relief (optional depth_tex + graceful procedural micro-relief),
// silky smooth anti-aliased alpha edges (ZERO ALPHA_SCISSOR staircase!), deep grounded foot-to-plinth AO,
// directional sunlit key-to-cool-sky relighting, warm rim highlights, and live local OmniLight3D response.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D depth_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;

uniform bool use_normal_map = false;
uniform bool use_depth_map = false;
uniform float parallax_depth : hint_range(0.0, 0.08) = 0.0;
uniform bool flip_h = false;
uniform vec4 biome_tint : source_color = vec4(1.0, 0.99, 0.96, 1.0);
uniform vec4 rim_tint : source_color = vec4(1.0, 0.92, 0.74, 1.0);
uniform vec4 sky_fill_tint : source_color = vec4(0.54, 0.74, 1.0, 1.0);
uniform float emission_boost : hint_range(0.0, 4.0) = 1.25;
uniform float acted_dim : hint_range(0.0, 1.0) = 0.0;
uniform float ghost_alpha : hint_range(0.0, 1.0) = 1.0;

// Gentle top-edge wind sway (anchored cleanly at feet where UV.y -> 1.0)
uniform vec2 wind_sway = vec2(0.0, 0.0);
uniform float sway_strength : hint_range(0.0, 0.12) = 0.018;
uniform float lean_x : hint_range(-0.35, 0.35) = 0.0;

// Dynamic elemental status overlays
uniform float wet_amount : hint_range(0.0, 1.0) = 0.0;
uniform float oiled_amount : hint_range(0.0, 1.0) = 0.0;
uniform float brittle_amount : hint_range(0.0, 1.0) = 0.0;
uniform float spark_amount : hint_range(0.0, 1.0) = 0.0;
uniform float blight_amount : hint_range(0.0, 1.0) = 0.0;
uniform float burn_amount : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.86, 1.0);

varying float v_relief_ao;

float sample_relief_height(vec2 uv) {
	if (use_depth_map) {
		return texture(depth_tex, uv).r;
	}
	vec4 c = texture(albedo_tex, uv);
	float luma = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	return clamp((0.35 + luma * 0.55) * c.a, 0.0, 1.0);
}

void vertex() {
	float height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway_curve = height_factor * height_factor;
	float wave = sin(TIME * 2.6 + MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 1.3);
	VERTEX.x += (wind_sway.x * (0.65 + 0.35 * wave) * sway_strength + lean_x) * sway_curve;
	VERTEX.z += wind_sway.y * (0.65 + 0.35 * wave) * sway_strength * sway_curve;
}

void fragment() {
	vec2 base_uv = vec2(flip_h ? (1.0 - UV.x) : UV.x, UV.y);
	vec4 base_tex = texture(albedo_tex, base_uv);

	// 2.5D Parallax Occlusion Relief (gentle view-dependent sculptural depth as camera orbits!)
	vec2 uv = base_uv;
	float relief_h = 0.5;
	float eff_depth = use_depth_map ? parallax_depth : (parallax_depth * 0.38);
	if (eff_depth > 0.001 && base_tex.a > 0.04) {
		vec3 v_dir = normalize(VIEW);
		float vx = dot(v_dir, TANGENT) * (flip_h ? -1.0 : 1.0);
		float vy = dot(v_dir, BINORMAL);
		float vz = max(0.35, abs(dot(v_dir, NORMAL)));
		vec2 p_dir = clamp(vec2(vx, vy) / vz, vec2(-1.4), vec2(1.4)) * eff_depth;

		// Softly attenuate parallax at outer silhouette margin so cutout edges NEVER clip!
		float edge_safe = smoothstep(0.04, 0.65, base_tex.a);
		p_dir *= edge_safe;

		const int STEPS = 5;
		float layer_step = 1.0 / float(STEPS);
		float cur_layer = 1.0;
		vec2 cur_uv = base_uv + p_dir * 0.5;
		vec2 delta_uv = p_dir * layer_step;
		float cur_h = sample_relief_height(clamp(cur_uv, vec2(0.003), vec2(0.997)));
		for (int i = 0; i < STEPS; i++) {
			if (cur_layer <= cur_h) {
				break;
			}
			cur_uv -= delta_uv;
			cur_layer -= layer_step;
			cur_h = sample_relief_height(clamp(cur_uv, vec2(0.003), vec2(0.997)));
		}
		vec2 clamped_uv = clamp(cur_uv, vec2(0.003), vec2(0.997));
		vec4 shifted_tex = texture(albedo_tex, clamped_uv);
		// Blend cleanly back to base_uv near silhouette edge to guarantee razor-smooth alpha!
		float blend_k = smoothstep(0.18, 0.85, shifted_tex.a) * edge_safe;
		uv = mix(base_uv, clamped_uv, blend_k);
		relief_h = cur_h;
	}

	vec4 tex = texture(albedo_tex, uv);
	// Always anchor outer alpha cleanly to anti-aliased boundary (ZERO ALPHA_SCISSOR!)
	float a = max(tex.a, base_tex.a * 0.92) * ghost_alpha;
	if (a < 0.015) {
		discard;
	}
	v_relief_ao = mix(0.84, 1.04, relief_h);

	vec3 col = tex.rgb * biome_tint.rgb;
	col *= mix(1.0, v_relief_ao, use_depth_map ? 0.55 : 0.20);

	// Soft grounded foot-to-floor contact AO uniting bare feet with sunlit snow/stone
	float foot_ao = mix(1.0, 0.84, smoothstep(0.88, 0.995, UV.y));
	col *= foot_ao;

	// Subtle desaturation when hero has already spent main action this turn
	if (acted_dim > 0.01) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(luma) * 0.86, acted_dim * 0.52);
	}

	// Coating tints (clean tactile material shifts)
	if (oiled_amount > 0.01) {
		float irid = 0.5 + 0.5 * sin(uv.y * 22.0 + TIME * 2.2);
		vec3 oil_col = mix(vec3(0.26, 0.16, 0.08), vec3(0.56, 0.32, 0.44), irid * 0.38);
		col = mix(col, col * 0.68 + oil_col * 0.38, oiled_amount * 0.65);
	}
	if (wet_amount > 0.01) {
		col = mix(col, col * vec3(0.82, 0.94, 1.08), wet_amount * 0.45);
	}

	// Porcelain fracture hint when BRITTLE
	vec3 extra_em = vec3(0.0);
	if (brittle_amount > 0.01) {
		float crack = abs(sin((uv.x * 14.0 + uv.y * 9.0) * 3.14159)) * abs(sin((uv.x * 8.0 - uv.y * 15.0) * 3.14159));
		float line = smoothstep(0.045, 0.01, crack);
		extra_em += vec3(0.95, 0.90, 1.0) * line * brittle_amount * 0.80;
	}

	// Animated elemental aura rims
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	if (spark_amount > 0.01) {
		float pulse = 0.65 + 0.35 * sin(TIME * 14.0 + uv.y * 18.0);
		extra_em += mix(vec3(1.0, 0.88, 0.25), vec3(0.65, 0.48, 1.0), 0.35) * (0.24 + rim * 0.68) * pulse * spark_amount;
	}
	if (blight_amount > 0.01) {
		float pulse = 0.65 + 0.35 * sin(TIME * 5.0 - uv.y * 12.0);
		extra_em += vec3(0.24, 0.92, 0.42) * (0.20 + rim * 0.62) * pulse * blight_amount;
	}
	if (burn_amount > 0.01) {
		float pulse = 0.7 + 0.3 * sin(TIME * 11.0 + uv.x * 14.0);
		extra_em += vec3(1.0, 0.40, 0.12) * (0.24 + rim * 0.72) * pulse * burn_amount;
	}

	vec3 em_mask = texture(emission_tex, uv).rgb * emission_boost * (1.0 - acted_dim * 0.35);
	col = mix(col, flash_color.rgb, flash_amount * 0.80);

	// Smooth alpha edges (ZERO ALPHA_SCISSOR_THRESHOLD staircase!)
	ALBEDO = col;
	ALPHA = a;
	ROUGHNESS = clamp(0.80 - wet_amount * 0.56 - oiled_amount * 0.52, 0.12, 0.90);
	METALLIC = oiled_amount * 0.26;
	EMISSION = em_mask + extra_em + flash_color.rgb * (flash_amount * 0.55);
	BACKLIGHT = rim_tint.rgb * 0.14;

	if (use_normal_map) {
		vec3 nm = texture(normal_tex, uv).rgb;
		if (flip_h) {
			nm.r = 1.0 - nm.r;
		}
		NORMAL_MAP = nm;
		NORMAL_MAP_DEPTH = 1.05;
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Rich museum key-to-shadow sculpting + real diorama cast shadow integration!
		float ndl = max(dot(NORMAL, LIGHT), 0.0);
		float soft_shadow = mix(0.50, 0.98, ATTENUATION);
		float sculpt = mix(0.78, 1.16, ndl);
		DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR / PI) * (soft_shadow * sculpt * 0.86);

		// Cool ambient sky bounce on shadow-facing normal facets
		float back_fill = clamp(1.0 - ndl, 0.0, 1.0);
		DIFFUSE_LIGHT += ALBEDO * sky_fill_tint.rgb * back_fill * 0.065;

		// Crisp directional warm rim-light unifying figurine silhouettes with sunlit sanctuary
		float rim_sun = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6) * (0.30 + 0.70 * ndl);
		SPECULAR_LIGHT += LIGHT_COLOR * rim_tint.rgb * rim_sun * ATTENUATION * 0.24;

		if (wet_amount > 0.05 || oiled_amount > 0.05) {
			vec3 h = normalize(LIGHT + VIEW);
			float sp = pow(max(dot(NORMAL, h), 0.0), 46.0);
			SPECULAR_LIGHT += LIGHT_COLOR * sp * ATTENUATION * max(wet_amount, oiled_amount) * 0.65;
		}
	} else {
		// Warm lanterns, blazing fire tiles & molten forge slag cast vivid local bounce onto figurines!
		float ndl = max(dot(NORMAL, LIGHT), 0.22);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (ndl * ATTENUATION * 1.05);
	}
}
