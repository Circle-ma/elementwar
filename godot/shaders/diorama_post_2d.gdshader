shader_type canvas_item;

// Subtle miniature tilt-shift depth-of-field + warm sunlit vignette for SubViewportContainer.

uniform float dof_strength : hint_range(0.0, 1.0) = 0.55;
uniform float focus_y : hint_range(0.2, 0.8) = 0.52;
uniform float focus_band : hint_range(0.10, 0.45) = 0.28;
uniform float vignette_strength : hint_range(0.0, 0.45) = 0.14;
uniform vec4 warm_tint : source_color = vec4(1.0, 0.96, 0.88, 1.0);

void fragment() {
	vec2 uv = UV;
	vec4 base = texture(TEXTURE, uv);
	vec3 col = base.rgb;

	if (dof_strength > 0.01) {
		float dist = max(0.0, abs(uv.y - focus_y) - focus_band);
		float blur_k = smoothstep(0.0, 0.34, dist) * dof_strength;
		if (blur_k > 0.01) {
			vec2 px = TEXTURE_PIXEL_SIZE * (2.6 * blur_k);
			vec3 acc = col * 0.24;
			acc += texture(TEXTURE, uv + vec2(px.x, 0.0)).rgb * 0.11;
			acc += texture(TEXTURE, uv - vec2(px.x, 0.0)).rgb * 0.11;
			acc += texture(TEXTURE, uv + vec2(0.0, px.y)).rgb * 0.11;
			acc += texture(TEXTURE, uv - vec2(0.0, px.y)).rgb * 0.11;
			acc += texture(TEXTURE, uv + vec2(px.x, px.y) * 0.72).rgb * 0.08;
			acc += texture(TEXTURE, uv + vec2(-px.x, px.y) * 0.72).rgb * 0.08;
			acc += texture(TEXTURE, uv + vec2(px.x, -px.y) * 0.72).rgb * 0.08;
			acc += texture(TEXTURE, uv + vec2(-px.x, -px.y) * 0.72).rgb * 0.08;
			col = mix(col, acc, blur_k);
		}
	}

	// Gentle sunlit corner framing (keeps center diorama crystal clear)
	vec2 centered = (uv - vec2(0.5)) * vec2(1.15, 1.0);
	float vig = smoothstep(0.45, 0.98, length(centered));
	col = mix(col, col * vec3(0.84, 0.80, 0.76), vig * vignette_strength);
	col *= mix(vec3(1.0), warm_tint.rgb, 0.10);

	COLOR = vec4(col, base.a);
}
