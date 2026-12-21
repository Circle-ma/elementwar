shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_schlick_ggx;

// Crisp Museum-Grade 2.5D Sculpted Japanese Papercraft Figurine Shader (Zero Flicker / Strobe)
// Uses 2K Albedo, Normal, Emission & single-tap Depth relief AO for sculptural paper presence,
// silky anti-aliased alpha edges, grounded contact AO, and harmonious directional studio lighting.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D depth_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;

uniform bool use_normal_map = false;
uniform bool use_depth_map = false;
uniform bool flip_h = false;
uniform vec4 biome_tint : source_color = vec4(1.0, 0.99, 0.96, 1.0);
uniform vec4 rim_tint : source_color = vec4(1.0, 0.92, 0.74, 1.0);
uniform vec4 sky_fill_tint : source_color = vec4(0.54, 0.74, 1.0, 1.0);
uniform float emission_boost : hint_range(0.0, 4.0) = 1.20;
uniform float acted_dim : hint_range(0.0, 1.0) = 0.0;
uniform float ghost_alpha : hint_range(0.0, 1.0) = 1.0;

// Gentle top-edge wind sway anchored cleanly at feet (UV.y -> 1.0)
uniform vec2 wind_sway = vec2(0.0, 0.0);
uniform float sway_strength : hint_range(0.0, 0.12) = 0.014;
uniform float lean_x : hint_range(-0.35, 0.35) = 0.0;

// Dynamic elemental status overlays (calm, refined, non-strobing)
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
	float wave = sin(TIME * 2.0 + MODEL_MATRIX[3].x * 1.5 + MODEL_MATRIX[3].z * 1.2);
	VERTEX.x += (wind_sway.x * (0.65 + 0.35 * wave) * sway_strength + lean_x) * sway_curve;
	VERTEX.z += wind_sway.y * (0.65 + 0.35 * wave) * sway_strength * sway_curve;
}

void fragment() {
	vec2 uv = vec2(flip_h ? (1.0 - UV.x) : UV.x, UV.y);
	vec4 tex = texture(albedo_tex, uv);
	float a = tex.a * ghost_alpha;
	if (a < 0.015) {
		discard;
	}

	vec3 col = tex.rgb * biome_tint.rgb;
	if (use_depth_map) {
		float dh = texture(depth_tex, uv).r;
		col *= mix(0.90, 1.05, dh);
	}

	// Grounded foot-to-floor contact AO uniting bare feet with sunlit stone/snow
	float foot_ao = mix(1.0, 0.84, smoothstep(0.88, 0.995, UV.y));
	col *= foot_ao;

	// Subtle desaturation when hero has spent main action this turn
	if (acted_dim > 0.01) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(luma) * 0.86, acted_dim * 0.50);
	}

	// Tactile coating shifts
	if (oiled_amount > 0.01) {
		float irid = 0.5 + 0.5 * sin(uv.y * 18.0 + TIME * 1.6);
		vec3 oil_col = mix(vec3(0.26, 0.16, 0.08), vec3(0.54, 0.32, 0.42), irid * 0.36);
		col = mix(col, col * 0.68 + oil_col * 0.38, oiled_amount * 0.65);
	}
	if (wet_amount > 0.01) {
		col = mix(col, col * vec3(0.82, 0.94, 1.08), wet_amount * 0.44);
	}

	// Elemental status auras (steady luminous vellum shimmer, zero high-frequency strobe!)
	vec3 extra_em = vec3(0.0);
	if (brittle_amount > 0.01) {
		float crack = abs(sin((uv.x * 14.0 + uv.y * 9.0) * 3.14159)) * abs(sin((uv.x * 8.0 - uv.y * 15.0) * 3.14159));
		float line = smoothstep(0.045, 0.01, crack);
		extra_em += vec3(0.95, 0.90, 1.0) * line * brittle_amount * 0.75;
	}
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	if (spark_amount > 0.01) {
		float pulse = 0.84 + 0.16 * sin(TIME * 3.4 + uv.y * 10.0);
		extra_em += mix(vec3(1.0, 0.88, 0.28), vec3(0.66, 0.50, 1.0), 0.35) * (0.20 + rim * 0.62) * pulse * spark_amount;
	}
	if (blight_amount > 0.01) {
		float pulse = 0.84 + 0.16 * sin(TIME * 2.8 - uv.y * 8.0);
		extra_em += vec3(0.24, 0.92, 0.42) * (0.18 + rim * 0.58) * pulse * blight_amount;
	}
	if (burn_amount > 0.01) {
		float pulse = 0.84 + 0.16 * sin(TIME * 3.8 + uv.x * 10.0);
		extra_em += vec3(1.0, 0.42, 0.12) * (0.22 + rim * 0.66) * pulse * burn_amount;
	}

	vec3 em_mask = texture(emission_tex, uv).rgb * emission_boost * (1.0 - acted_dim * 0.35);
	col = mix(col, flash_color.rgb, flash_amount * 0.80);

	ALBEDO = col;
	ALPHA = a;
	ROUGHNESS = clamp(0.80 - wet_amount * 0.54 - oiled_amount * 0.50, 0.12, 0.90);
	METALLIC = oiled_amount * 0.24;
	EMISSION = em_mask + extra_em + flash_color.rgb * (flash_amount * 0.52);
	BACKLIGHT = rim_tint.rgb * 0.14;

	if (use_normal_map) {
		vec3 nm = texture(normal_tex, uv).rgb;
		if (flip_h) {
			nm.r = 1.0 - nm.r;
		}
		NORMAL_MAP = nm;
		NORMAL_MAP_DEPTH = 0.98;
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float ndl = max(dot(NORMAL, LIGHT), 0.0);
		float soft_shadow = mix(0.54, 0.98, ATTENUATION);
		float sculpt = mix(0.80, 1.15, ndl);
		DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR / PI) * (soft_shadow * sculpt * 0.86);

		float back_fill = clamp(1.0 - ndl, 0.0, 1.0);
		DIFFUSE_LIGHT += ALBEDO * sky_fill_tint.rgb * back_fill * 0.085;

		float rim_sun = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5) * (0.30 + 0.70 * ndl);
		SPECULAR_LIGHT += LIGHT_COLOR * rim_tint.rgb * rim_sun * ATTENUATION * 0.22;

		if (wet_amount > 0.05 || oiled_amount > 0.05) {
			vec3 h = normalize(LIGHT + VIEW);
			float sp = pow(max(dot(NORMAL, h), 0.0), 44.0);
			SPECULAR_LIGHT += LIGHT_COLOR * sp * ATTENUATION * max(wet_amount, oiled_amount) * 0.60;
		}
	} else {
		float ndl = max(dot(NORMAL, LIGHT), 0.24);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (ndl * ATTENUATION * 0.95);
	}
}
