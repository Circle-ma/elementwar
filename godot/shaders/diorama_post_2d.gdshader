shader_type canvas_item;

// Ultra-Light Single-Tap Gallery Optical Vignette & Filmic Polish (Zero Grain Aliasing, Zero Shimmer).

uniform float dof_strength : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.24) = 0.09;
uniform float micro_contrast : hint_range(0.0, 0.18) = 0.025;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 cvec = UV - vec2(0.5);
	float dist = length(cvec * vec2(1.04, 1.02));

	vec3 col = base.rgb;
	vec3 s_curve = col * col * (3.0 - 2.0 * col);
	col = mix(col, s_curve, micro_contrast);

	float vig = smoothstep(0.52, 1.08, dist);
	col = mix(col, col * vec3(0.87, 0.90, 0.96), vig * (vignette_strength + dof_strength * 0.02));

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), base.a);
}
