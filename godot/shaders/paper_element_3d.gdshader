shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque;

// Translucent backlit stained-glass / vellum / curled cut-paper elemental surface & overlay shader.
// mode: 0=Water, 1=Ice, 2=Oil, 3=Wax, 4=Blaze, 5=VellumCloud, 6=TacticalInlay

uniform int mode = 0;
uniform vec4 primary_color : source_color = vec4(0.14, 0.70, 0.88, 0.88);
uniform vec4 accent_color : source_color = vec4(0.78, 0.96, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 6.0) = 0.6;
uniform float flow_speed : hint_range(0.0, 6.0) = 1.4;
uniform vec2 flow_dir = vec2(1.0, 0.0);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (mode == 4) {
		// Curled paper flame flicker anchored at bottom
		float tip = clamp(1.0 - UV.y, 0.0, 1.0);
		float w = sin(TIME * 7.5 + v_world_pos.x * 4.1 + v_world_pos.z * 3.7 + UV.y * 5.0);
		VERTEX.x += w * 0.055 * tip;
		VERTEX.z += cos(TIME * 6.2 + v_world_pos.z * 4.5) * 0.04 * tip;
	} else if (mode == 5) {
		// Gentle vellum cloud breathing & wind drift bob
		VERTEX.y += sin(TIME * 1.8 + v_world_pos.x * 1.9 + v_world_pos.z * 2.1) * 0.035;
	}
}

void fragment() {
	vec3 col = primary_color.rgb;
	float alpha = primary_color.a;
	vec3 em = vec3(0.0);
	float rough = 0.35;
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);

	if (mode == 0) {
		// Glossy translucent cerulean water with crisp paper-cut wave crests
		vec2 p = v_world_pos.xz * 2.6 - flow_dir * TIME * flow_speed * 0.55;
		float wave = sin(p.x * 3.2 + sin(p.y * 2.4)) * 0.5 + 0.5;
		float crest = smoothstep(0.76, 0.96, wave);
		col = mix(primary_color.rgb, accent_color.rgb, crest * 0.55 + fres * 0.35);
		em = accent_color.rgb * (crest * 0.25 + emission_strength * 0.2);
		rough = 0.14;
	} else if (mode == 1) {
		// Faceted origami ice sheet / crystal
		float facet = abs(sin(UV.x * 9.42 + UV.y * 6.28)) * 0.5 + 0.5;
		col = mix(primary_color.rgb, accent_color.rgb, fres * 0.65 + facet * 0.28);
		em = mix(primary_color.rgb, accent_color.rgb, 0.5) * (0.28 + fres * 0.55) * emission_strength;
		rough = 0.12;
	} else if (mode == 2) {
		// Glossy iridescent amber oil film
		float swirl = sin(v_world_pos.x * 4.0 + v_world_pos.z * 3.5 + TIME * 0.9) * 0.5 + 0.5;
		vec3 irid = mix(vec3(0.68, 0.38, 0.18), vec3(0.55, 0.32, 0.62), swirl);
		col = mix(primary_color.rgb, irid, fres * 0.6 + 0.2);
		rough = 0.10;
	} else if (mode == 3) {
		// Thick matte wax seal
		float ring = smoothstep(0.32, 0.48, length(UV - vec2(0.5)));
		col = mix(primary_color.rgb, accent_color.rgb, ring * 0.35);
		rough = 0.88;
	} else if (mode == 4) {
		// Multi-layered backlit curled paper flame
		float grad = clamp(UV.y, 0.0, 1.0);
		float flick = 0.82 + 0.18 * sin(TIME * 12.0 + v_world_pos.x * 5.0);
		col = mix(accent_color.rgb, primary_color.rgb, smoothstep(0.15, 0.85, 1.0 - grad));
		em = col * emission_strength * flick * (0.9 + 0.5 * grad);
		rough = 0.55;
	} else if (mode == 5) {
		// Semi-transparent vellum smoke/vapor cloud (keeps units readable underneath!)
		float edge = smoothstep(0.49, 0.18, length(UV - vec2(0.5)));
		col = mix(primary_color.rgb, accent_color.rgb, fres * 0.45);
		em = accent_color.rgb * emission_strength * (0.25 + fres * 0.5);
		alpha = primary_color.a * edge;
		rough = 0.92;
	} else {
		// Mode 6: Crisp hollow-center glowing tactical perimeter frame (lets deep water/oil/ice shine through!)
		float pulse = 0.80 + 0.20 * sin(TIME * 4.5 + dot(UV, flow_dir) * 8.0);
		float edge_d = max(abs(UV.x - 0.5), abs(UV.y - 0.5));
		float rim = smoothstep(0.36, 0.46, edge_d);
		col = mix(primary_color.rgb, accent_color.rgb, rim * 0.72);
		em = col * emission_strength * pulse * (0.20 + rim * 0.95);
		alpha = clamp(primary_color.a * (0.14 + rim * 0.84) * pulse, 0.0, 0.94);
		rough = 0.4;
	}

	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = rough;
	EMISSION = em;
}
