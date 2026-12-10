shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

// 3D Pre-rendered Japanese Papercraft Figurine Shader
// Prevents double-darkening on studio-lit AI renders while enabling live normal-mapped
// local elemental relighting (fire/spark/frost), wind sway, coating sheen & glow masks.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;

uniform bool use_normal_map = false;
uniform bool flip_h = false;
uniform vec4 biome_tint : source_color = vec4(1.0, 0.99, 0.96, 1.0);
uniform float emission_boost : hint_range(0.0, 4.0) = 1.35;
uniform float acted_dim : hint_range(0.0, 1.0) = 0.0;
uniform float ghost_alpha : hint_range(0.0, 1.0) = 1.0;

// Gentle top-edge wind sway (anchored cleanly at feet where UV.y -> 1.0)
uniform vec2 wind_sway = vec2(0.0, 0.0);
uniform float sway_strength : hint_range(0.0, 0.12) = 0.022;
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
	// UV.y = 0 at top of sprite, 1 at feet. Lock feet firmly to the brass plinth.
	float height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway_curve = height_factor * height_factor;
	float wave = sin(TIME * 2.8 + MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 1.3);
	VERTEX.x += (wind_sway.x * (0.65 + 0.35 * wave) * sway_strength + lean_x) * sway_curve;
	VERTEX.z += wind_sway.y * (0.65 + 0.35 * wave) * sway_strength * sway_curve;
}

void fragment() {
	vec2 uv = vec2(flip_h ? (1.0 - UV.x) : UV.x, UV.y);
	vec4 tex = texture(albedo_tex, uv);
	float a = tex.a * ghost_alpha;
	if (a < 0.04) {
		discard;
	}

	vec3 col = tex.rgb * biome_tint.rgb;

	// Subtle desaturation when hero has already spent main action this turn
	if (acted_dim > 0.01) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(luma) * 0.88, acted_dim * 0.52);
	}

	// Coating tints (clean tactile material shifts)
	if (oiled_amount > 0.01) {
		float irid = 0.5 + 0.5 * sin(uv.y * 22.0 + TIME * 2.2);
		vec3 oil_col = mix(vec3(0.32, 0.20, 0.12), vec3(0.58, 0.34, 0.42), irid * 0.35);
		col = mix(col, col * 0.72 + oil_col * 0.38, oiled_amount * 0.65);
	}
	if (wet_amount > 0.01) {
		col = mix(col, col * vec3(0.84, 0.95, 1.06), wet_amount * 0.45);
	}

	// Porcelain fracture hint when BRITTLE
	vec3 extra_em = vec3(0.0);
	if (brittle_amount > 0.01) {
		float crack = abs(sin((uv.x * 14.0 + uv.y * 9.0) * 3.14159)) * abs(sin((uv.x * 8.0 - uv.y * 15.0) * 3.14159));
		float line = smoothstep(0.045, 0.01, crack);
		extra_em += vec3(0.95, 0.90, 1.0) * line * brittle_amount * 0.85;
	}

	// Animated elemental aura rims
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	if (spark_amount > 0.01) {
		float pulse = 0.65 + 0.35 * sin(TIME * 14.0 + uv.y * 18.0);
		extra_em += mix(vec3(1.0, 0.88, 0.25), vec3(0.65, 0.48, 1.0), 0.35) * (0.28 + rim * 0.7) * pulse * spark_amount;
	}
	if (blight_amount > 0.01) {
		float pulse = 0.65 + 0.35 * sin(TIME * 5.0 - uv.y * 12.0);
		extra_em += vec3(0.24, 0.92, 0.42) * (0.22 + rim * 0.65) * pulse * blight_amount;
	}
	if (burn_amount > 0.01) {
		float pulse = 0.7 + 0.3 * sin(TIME * 11.0 + uv.x * 14.0);
		extra_em += vec3(1.0, 0.40, 0.12) * (0.28 + rim * 0.75) * pulse * burn_amount;
	}

	vec3 em_mask = texture(emission_tex, uv).rgb * emission_boost * (1.0 - acted_dim * 0.35);
	col = mix(col, flash_color.rgb, flash_amount * 0.82);

	ALBEDO = col;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = clamp(0.84 - wet_amount * 0.56 - oiled_amount * 0.48, 0.16, 0.92);
	METALLIC = oiled_amount * 0.22;
	EMISSION = em_mask + extra_em + flash_color.rgb * (flash_amount * 0.65);

	if (use_normal_map) {
		vec3 nm = texture(normal_tex, uv).rgb;
		if (flip_h) {
			nm.r = 1.0 - nm.r;
		}
		NORMAL_MAP = nm;
		NORMAL_MAP_DEPTH = 1.0;
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Preserve rich studio-rendered papercraft contrast without ambient+sun double blowout!
		float soft_shadow = mix(0.68, 0.90, ATTENUATION);
		DIFFUSE_LIGHT += ALBEDO * (LIGHT_COLOR / PI) * soft_shadow * 0.88;
		if (wet_amount > 0.05 || oiled_amount > 0.05) {
			vec3 h = normalize(LIGHT + VIEW);
			float sp = pow(max(dot(NORMAL, h), 0.0), 36.0);
			SPECULAR_LIGHT += LIGHT_COLOR * sp * ATTENUATION * max(wet_amount, oiled_amount) * 0.45;
		}
	} else {
		// Dynamic local fire, lightning & frost lights sculpt across the synthesized normal map!
		float ndl = max(dot(NORMAL, LIGHT), 0.15);
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (ndl * ATTENUATION * 0.85);
	}
}
