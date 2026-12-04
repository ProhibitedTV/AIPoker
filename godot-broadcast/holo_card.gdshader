shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

uniform vec4 edge_tone : source_color = vec4(0.22, 0.85, 1.0, 1.0);
uniform vec4 panel_tone : source_color = vec4(0.035, 0.11, 0.18, 1.0);
uniform bool sealed = false;

// Rounded projection, in aspect-correct card coordinates.
float rounded_card(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}
float line_at(float value, float feather) {
	return 1.0 - smoothstep(0.0, feather, abs(value));
}
float cell_line(float value, float feather) {
	return line_at(fract(value + 0.5) - 0.5, feather);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(0.7, 1.0);
	float d = rounded_card(p, vec2(0.318, 0.463), 0.042);
	float aa = max(fwidth(d), 0.0009);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float bloom = exp(-abs(d + 0.004) * 105.0);
	float border = line_at(d + 0.005, 0.004 + aa);
	float rail = line_at(rounded_card(p, vec2(0.294, 0.437), 0.033), 0.002 + aa);
	float in_panel = 1.0 - smoothstep(-0.006, 0.006, d + 0.028);
	float grid = max(cell_line(p.x * 18.0, 0.047), cell_line(p.y * 18.0, 0.047));
	float outside_glyph_center = smoothstep(0.12, 0.3, length(p));
	float dot_grid = cell_line(p.x * 72.0, 0.12) * cell_line(p.y * 72.0, 0.12);
	// A broad scan drifts gently and never touches the rank or suit.
	float scan = line_at(fract(UV.y - TIME * 0.14) - 0.5, 0.09);
	float detail = grid * (0.025 + 0.09 * outside_glyph_center)
		+ dot_grid * 0.065 * outside_glyph_center + scan * 0.035;
	float end_marks = step(abs(p.y), 0.399) * step(0.363, abs(p.y));
	end_marks *= step(abs(p.x), 0.268) * cell_line(p.x * 27.0, 0.19);
	float reflected = 1.0 - smoothstep(0.001, 0.205, abs(p.y + 0.35 * p.x + 0.20));
	vec3 ink = panel_tone.rgb * (0.65 + UV.y * 0.72 + reflected * 0.30);
	if (sealed) {
		// All covered cards use this same opaque crest, independent of their suit.
		vec2 mark = vec2(p.x + p.y * 0.52, p.y);
		float crest = step(abs(mark.y), 0.084) * (
			step(abs(mark.x - 0.052), 0.023) + step(abs(mark.x + 0.052), 0.023));
		detail = 0.11 * crest + 0.035 * grid;
	}
	float accents = in_panel * (detail + end_marks * 0.16) + rail * 0.24 + bloom * 0.225;
	ALBEDO = clamp(ink + edge_tone.rgb * accents + mix(edge_tone.rgb, vec3(1.0), 0.29) * border, vec3(0.0), vec3(1.0));
	ALPHA = inside * (sealed ? 1.0 : clamp(0.77 + border * 0.23 + bloom * 0.17, 0.0, 1.0))
		+ (1.0 - inside) * bloom * 0.23;
	ALPHA_SCISSOR_THRESHOLD = 0.015;
}
