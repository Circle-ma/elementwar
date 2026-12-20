shader_type canvas_item;

// Next-Gen Optical Macro Tilt-Shift Post-Grade (100% Crisp Center Board, Zero Warm Smear!)
// Adds ultra-subtle outer-15% peripheral lens chromatic dispersion (0.45px), delicate cotton-paper
// micro-grain (0.009), and a feather-soft gallery vignette strictly outside the 8x8 tactical board.

uniform float dof_strength : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.24) = 0.08;
uniform float micro_contrast : hint_range(0.0, 0.18) = 0.03;
uniform float grain_strength : hint_range(0.0, 0.04) = 0.008;
uniform float ca_strength : hint_range(0.0, 0.003) = 0.00045;

float hash_grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
}

void fragment() {
	vec2 uv = UV;
	vec2 cvec = uv - vec2(0.5);
	float dist = length(cvec * vec2(1.06, 1.02));
	float outer_mask = smoothstep(0.46, 0.88, dist);

	// Whisper-subtle outer-margin chromatic aberration (zero center softness!)
	vec2 ca_off = normalize(cvec + vec2(1e-5)) * (ca_strength * outer_mask * (0.4 + 0.6 * dof_strength));
	float r = texture(TEXTURE, clamp(uv + ca_off, vec2(0.001), vec2(0.999))).r;
	vec4 base = texture(TEXTURE, uv);
	float b = texture(TEXTURE, clamp(uv - ca_off, vec2(0.001), vec2(0.999))).b;
	vec3 col = vec3(mix(base.r, r, outer_mask), base.g, mix(base.b, b, outer_mask));

	// Gentle neutral filmic micro-contrast preserving radiant AgX highlights & cool frost shadows
	vec3 s_curve = col * col * (3.0 - 2.0 * col);
	col = mix(col, s_curve, micro_contrast);

	// Delicate outer-corner gallery framing (cool-neutral, never muddy brown)
	float vig = smoothstep(0.54, 1.08, dist);
	col = mix(col, col * vec3(0.88, 0.90, 0.95), vig * vignette_strength);

	// Ultra-fine museum cotton-paper film grain
	col += vec3(hash_grain(uv * vec2(1600.0, 900.0)) * grain_strength);

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), base.a);
}
