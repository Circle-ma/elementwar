shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// World-space Japanese Tant cotton paper fiber shader for 3D cardstock terrain,
// bridges, walls, moss tufts, and champagne-brass inlays.

uniform vec4 base_color : source_color = vec4(0.93, 0.90, 0.83, 1.0);
uniform vec4 edge_color : source_color = vec4(0.84, 0.78, 0.68, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.45, 0.51, 0.66, 1.0);
uniform float grain_strength : hint_range(0.0, 0.25) = 0.055;
uniform float grain_scale : hint_range(2.0, 60.0) = 18.0;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.86;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float bevel_highlight : hint_range(0.0, 0.4) = 0.10;
uniform float shadow_lift : hint_range(0.0, 0.45) = 0.22;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 6.0) = 0.0;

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
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float tant_paper_grain(vec3 wp, vec3 wn) {
	vec3 an = abs(wn);
	vec2 uv = (an.y >= an.x && an.y >= an.z) ? wp.xz : ((an.x > an.z) ? wp.zy : wp.xy);
	float fine = value_noise(uv * grain_scale);
	float fiber_x = value_noise(vec2(uv.x * grain_scale * 2.2, uv.y * grain_scale * 0.55));
	float fiber_y = value_noise(vec2(uv.x * grain_scale * 0.55, uv.y * grain_scale * 2.2));
	float broad = value_noise(uv * (grain_scale * 0.18));
	return (fine * 0.45 + fiber_x * 0.22 + fiber_y * 0.22 + broad * 0.11) - 0.5;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float grain = tant_paper_grain(v_world_pos, v_world_normal);
	float is_side = 1.0 - smoothstep(0.55, 0.92, abs(v_world_normal.y));
	vec3 col = mix(base_color.rgb, edge_color.rgb, is_side * 0.72);
	col *= COLOR.rgb;
	col += vec3(grain * grain_strength);

	// Crisp subtle cut-paper top rim glint
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	col += vec3(bevel_highlight * rim * (1.0 - metallic_val * 0.5));

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(roughness_val + grain * 0.08, 0.08, 1.0);
	METALLIC = metallic_val;
	EMISSION = emission_color.rgb * emission_strength;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	if (LIGHT_IS_DIRECTIONAL) {
		float lit = ndl * ATTENUATION;
		// Balanced painterly cardstock shading: crisp warm lit faces + airy cool shadow lift (zero blowout!)
		vec3 shadow_col = shadow_tint.rgb * (shadow_lift * 0.55);
		vec3 sun_contrib = (LIGHT_COLOR / PI) * 0.78;
		vec3 contrib = mix(shadow_col, sun_contrib, lit);
		DIFFUSE_LIGHT += ALBEDO * contrib;
		if (metallic_val > 0.15) {
			vec3 half_v = normalize(LIGHT + VIEW);
			float spec = pow(max(dot(NORMAL, half_v), 0.0), mix(16.0, 64.0, 1.0 - ROUGHNESS));
			SPECULAR_LIGHT += LIGHT_COLOR * spec * ATTENUATION * (0.28 + metallic_val * 0.52);
		}
	} else {
		// Dynamic local elemental lights (blaze orange, lightning gold, frost aqua)
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (ndl * ATTENUATION * 0.65);
	}
}
