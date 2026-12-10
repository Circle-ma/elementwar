shader_type canvas_item;

// Embossed Champagne-Gold Foil Glint Shader for Sealed Artifact Bas-Relief Tarot Cards.

uniform sampler2D foil_mask : source_color, hint_default_black;
uniform bool use_foil_mask = false;
uniform vec2 hover_uv = vec2(0.5, 0.5);
uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float selected_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 foil_color : source_color = vec4(1.0, 0.91, 0.62, 1.0);

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float mask_w = 0.35;
	if (use_foil_mask) {
		vec3 fm = texture(foil_mask, UV).rgb;
		mask_w = clamp(max(fm.r, max(fm.g, fm.b)) * 1.45, 0.12, 1.0);
	}

	// Diagonal sweeping champagne-gold foil sheen responsive to cursor & idle shimmer
	float sweep_pos = mix(fract(TIME * 0.22) * 1.8 - 0.4, hover_uv.x * 0.9 + hover_uv.y * 0.5, hover_amount);
	float diag = UV.x * 0.8 + UV.y * 0.55;
	float band = exp(-pow((diag - sweep_pos) * 7.5, 2.0));

	float border_d = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float rim_gold = smoothstep(0.045, 0.008, border_d) * (0.28 + selected_amount * 0.62 + hover_amount * 0.35);

	float glint = band * mask_w * (0.16 + hover_amount * 0.58 + selected_amount * 0.24);
	vec3 col = base.rgb + foil_color.rgb * (glint + rim_gold * 0.55);

	COLOR = vec4(col, base.a);
}
