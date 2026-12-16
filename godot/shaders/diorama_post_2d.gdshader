shader_type canvas_item;

// Next-Gen Museum Miniature Filmic Post-Grade (100% Razor-Sharp Gameplay Clarity, Zero Blur!)
// Adds subtle museum-lens shadow/highlight contrast, luminous sunlit highlight warmth,
// and soft outer-corner framing strictly outside the 8x8 tactical sanctuary.

uniform float dof_strength : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.35) = 0.16;
uniform float micro_contrast : hint_range(0.0, 0.25) = 0.06;
uniform vec4 warm_tint : source_color = vec4(1.0, 0.985, 0.955, 1.0);

void fragment() {
	vec2 uv = UV;
	vec4 base = texture(TEXTURE, uv);
	vec3 col = base.rgb;

	// Gentle filmic S-curve micro-contrast for deeper darks and luminous sunlit highlights
	vec3 s_curve = col * col * (3.0 - 2.0 * col);
	col = mix(col, s_curve, micro_contrast);

	// Subtle outer-edge gallery lens vignette strictly framing the periphery
	vec2 centered = (uv - vec2(0.5)) * vec2(1.06, 1.02);
	float vig = smoothstep(0.52, 1.08, length(centered));
	col = mix(col, col * vec3(0.78, 0.79, 0.84), vig * vignette_strength);

	// Delicate warm highlight kiss without tinting cool frost shadows
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col *= mix(vec3(1.0), warm_tint.rgb, 0.05 + smoothstep(0.55, 0.95, luma) * 0.05);

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), base.a);
}
