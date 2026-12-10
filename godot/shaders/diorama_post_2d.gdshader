shader_type canvas_item;

// Razor-sharp sunlit atelier color grade & subtle outer corner framing (ZERO gameplay blur!).
// Keeps Retina HiDPI 3D diorama pixels 100% crisp across every tile and figurine.

uniform float dof_strength : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 0.35) = 0.09;
uniform vec4 warm_tint : source_color = vec4(1.0, 0.985, 0.95, 1.0);

void fragment() {
	vec2 uv = UV;
	vec4 base = texture(TEXTURE, uv);
	vec3 col = base.rgb;

	// Very subtle soft golden edge-only vignette strictly outside the central diorama
	vec2 centered = (uv - vec2(0.5)) * vec2(1.08, 1.02);
	float vig = smoothstep(0.58, 1.05, length(centered));
	col = mix(col, col * vec3(0.90, 0.87, 0.83), vig * vignette_strength);
	col *= mix(vec3(1.0), warm_tint.rgb, 0.06);

	COLOR = vec4(col, base.a);
}
