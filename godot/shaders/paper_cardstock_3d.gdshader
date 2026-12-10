shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Full Native Forward+ PBR Japanese Tant Cotton Paper, Carved Stone, Wood & Brushed Brass Shader
// Uses genuine Burley diffuse + Schlick-GGX + Sky IBL Reflections + SSAO/SSIL + Triplanar Albedo & Normal Maps!

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_albedo_tex = false;
uniform bool use_normal_tex = false;
uniform float tex_scale : hint_range(0.05, 8.0) = 0.48;
uniform float normal_depth : hint_range(0.0, 2.5) = 0.85;
uniform float tex_blend : hint_range(0.0, 1.0) = 0.86;

uniform vec4 base_color : source_color = vec4(0.92, 0.89, 0.82, 1.0);
uniform vec4 edge_color : source_color = vec4(0.76, 0.70, 0.60, 1.0);
uniform float grain_strength : hint_range(0.0, 0.20) = 0.032;
uniform float grain_scale : hint_range(2.0, 60.0) = 24.0;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.84;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float bevel_highlight : hint_range(0.0, 0.4) = 0.08;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.35;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 6.0) = 0.0;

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

vec2 triplanar_uv(vec3 wp, vec3 wn) {
	vec3 an = abs(wn);
	if (an.y >= an.x && an.y >= an.z) {
		return wp.xz;
	}
	return (an.x > an.z) ? wp.zy : wp.xy;
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wp_uv = triplanar_uv(v_world_pos, v_world_normal);
	vec2 tuv = wp_uv * tex_scale;
	float is_side = 1.0 - smoothstep(0.55, 0.90, abs(v_world_normal.y));
	float is_bevel = smoothstep(0.18, 0.55, abs(v_world_normal.y)) * (1.0 - smoothstep(0.75, 0.96, abs(v_world_normal.y)));

	// Subtle procedural cotton fiber variation so even smooth brass/untextured areas feel crafted
	float n_fine = value_noise(wp_uv * grain_scale) - 0.5;
	float n_broad = value_noise(wp_uv * (grain_scale * 0.22)) - 0.5;
	float micro = n_fine * 0.65 + n_broad * 0.35;

	vec3 col = mix(base_color.rgb, edge_color.rgb, is_side * 0.62);
	if (use_albedo_tex) {
		vec3 tex_c = texture(albedo_tex, tuv).rgb;
		// Preserve rich tactile paper fiber detail while honoring exact biome & checker contrast!
		vec3 blended = tex_c * mix(vec3(1.0), base_color.rgb * 1.10, 0.72);
		col = mix(col, mix(blended, blended * 0.78, is_side * 0.68), tex_blend);
	}
	col *= COLOR.rgb;
	col += vec3(micro * grain_strength);

	// Crisp warm sunlit chamfer edge glint on 45-degree beveled cardstock rims!
	col += vec3(is_bevel * bevel_highlight * 0.95);

	// Subtle layered paper deck lines along vertical side cuts
	if (is_side > 0.35 && metallic_val < 0.2) {
		float deck = sin(v_world_pos.y * 54.0) * 0.5 + 0.5;
		col *= mix(1.0, 0.91 + deck * 0.10, is_side * 0.72);
	}

	// Ground crevice AO darkening near chasm/floor joins
	float ao = 1.0 - ao_strength * smoothstep(0.45, -0.55, v_world_pos.y) * is_side;

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	AO = clamp(ao, 0.45, 1.0);
	ROUGHNESS = clamp(roughness_val + micro * 0.08 - is_bevel * 0.12, 0.08, 0.96);
	METALLIC = metallic_val;
	SPECULAR = mix(0.42, 0.78, metallic_val);
	EMISSION = emission_color.rgb * emission_strength;

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, tuv).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
}
