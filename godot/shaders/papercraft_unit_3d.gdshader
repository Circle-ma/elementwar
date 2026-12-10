shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_schlick_ggx;

// 3D Pre-rendered Japanese Papercraft Figurine Shader (Retina Mipmapped, Smooth Alpha Edges)
// Zero ALPHA_SCISSOR staircase artifacts: silky smooth anti-aliased alpha silhouettes,
// anisotropic mipmap sampling, grounded plinth contact AO, and live normal-mapped relighting.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;

uniform bool use_normal_map = false;
uniform bool flip_h = false;
uniform vec4 biome_tint : source_color = vec4(1.0, 0.99, 0.96, 1.0);
uniform float emission_boost : hint_range(0.0, 4.0) = 1.15;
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

void vertex() {
	float height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway_curve = height_factor * height_factor;
	float wave = sin(TIME * 2.6 + MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 1.3);
	VERTEX.x += (wind_sway.x * (0.65 + 0.35 * wave) * sway_strength + lean_x) * sway_curve;
	VERTEX.z += wind_sway.y * (0.65 + 0.35 * wave) * sway_strength * sway_curve;
}

void fragment() {
	vec2 uv = vec2(flip_h ? (1.0 - UV.x) : UV.x, UV.y);
	vec4 tex = texture(albedo_tex, uv);
	float a = tex.a * ghost_alpha;
	if (a < 0.02) {
		discard;
	}

	vec3 col = tex.rgb * biome_tint.rgb;

	// Grounding contact AO right where the figurine's feet touch the brass plinth
	float foot_ao = mix(1.0, 0.78, smoothstep(0.91, 0.995, UV.y));
	col *= foot_ao;

	// Subtle desaturation when hero has already spent main action this turn
	if (acted_dim > 0.01) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(luma) * 0.88, acted_dim * 0.50);
	}

	// Coating tints (clean tactile material shifts)
	if (oiled_amount > 0.01) {
		float irid = 0.5 + 0.5 * sin(uv.y * 22.0 + TIME * 2.2);
		vec3 oil_col = mix(vec3(0.28, 0.18, 0.10), vec3(0.54, 0.32, 0.42), irid * 0.35);
		col = mix(col, col * 0.72 + oil_col * 0.36, oiled_amount * 0.62);
	}
	if (wet_amount > 0.01) {
		col = mix(col, col * vec3(0.84, 0.95, 1.06), wet_amount * 0.42);
	}

	// Porcelain fracture hint when BRITTLE
	vec3 extra_em = vec3(0.0);
	if (brittle_amount > 0.01) {
		float crack = abs(sin((uv.x * 14.0 + uv.y * 9.0) * 3.14159)) * abs(sin((uv.x * 8.0 - uv.y * 15.0) * 3.14159));
		float line = smoothstep(0.045, 0.01, crack);
		extra_em += vec3(0.95, 0.90, 1.0) * line * brittle_amount * 0.75;
	}

	// Animated elemental aura rims
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.4);
	if (spark_amount > 0.01) {
		float pulse = 0.65 + 0.35 * sin(TIME * 14.0 + uv.y * 18.0);
		extra_em += mix(vec3(1.0, 0.88, 0.25), vec3(0.65, 0.48, 1.0), 0.35) * (0.24 + rim * 0.65) * pulse * spark_amount;
	}
	if (blight_amount > 0.01) {
		float pulse = 0.65 + 0.35 * sin(TIME * 5.0 - uv.y * 12.0);
		extra_em += vec3(0.24, 0.92, 0.42) * (0.20 + rim * 0.60) * pulse * blight_amount;
	}
	if (burn_amount > 0.01) {
		float pulse = 0.7 + 0.3 * sin(TIME * 11.0 + uv.x * 14.0);
		extra_em += vec3(1.0, 0.40, 0.12) * (0.24 + rim * 0.70) * pulse * burn_amount;
	}

	vec3 em_mask = texture(emission_tex, uv).rgb * emission_boost * (1.0 - acted_dim * 0.35);
	col = mix(col, flash_color.rgb, flash_amount * 0.80);

	// Smooth alpha edges (ZERO ALPHA_SCISSOR_THRESHOLD staircase!)
	ALBEDO = col;
	ALPHA = a;
	ROUGHNESS = clamp(0.84 - wet_amount * 0.56 - oiled_amount * 0.50, 0.14, 0.92);
	METALLIC = oiled_amount * 0.24;
	EMISSION = em_mask + extra_em + flash_color.rgb * (flash_amount * 0.55);

	if (use_normal_map) {
		vec3 nm = texture(normal_tex, uv).rgb;
		if (flip_h) {
			nm.r = 1.0 - nm.r;
		}
		NORMAL_MAP = nm;
		NORMAL_MAP_DEPTH = 0.85;
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Preserve studio-sculpted shading cleanly while receiving real soft diorama cast shadows!
		float soft_shadow = mix(0.64, 0.92, ATTENUATION);
		float sculpt = mix(0.92, 1.08, max(dot(NORMAL, LIGHT), 0.0));
		DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR / PI) * (soft_shadow * sculpt * 0.82);
		// Subtle warm golden rim highlight unifying figurine edges with the sunlit diorama
		float rim_sun = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0) * max(dot(NORMAL, LIGHT), 0.0);
		SPECULAR_LIGHT += LIGHT_COLOR * rim_sun * ATTENUATION * 0.14;
		if (wet_amount > 0.05 || oiled_amount > 0.05) {
			vec3 h = normalize(LIGHT + VIEW);
			float sp = pow(max(dot(NORMAL, h), 0.0), 42.0);
			SPECULAR_LIGHT += LIGHT_COLOR * sp * ATTENUATION * max(wet_amount, oiled_amount) * 0.55;
		}
	} else {
		float ndl = max(dot(NORMAL, LIGHT), 0.18);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (ndl * ATTENUATION * 0.88);
	}
}
