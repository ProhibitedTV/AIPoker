shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform float district_offset = 0.0;

// One opaque, low-cost skyline surface. Window framing and club interior
// are separate 3D meshes. No transparency stack, reflection pass or extra camera.
float noise_id(float n) {
	return fract(sin(n * 127.1 + 31.8) * 43758.5453);
}

float tower(vec2 uv, float count, float seed, bool lit, inout vec3 color) {
	float column = floor(uv.x * count);
	float id = column + seed;
	float h = noise_id(id);
	float roof = 0.46 + h * 0.46;
	float bottom = 1.0 - uv.y;
	float inside_x = abs(fract(uv.x * count) - 0.5);
	float w = 0.28 + noise_id(id + 50.0) * 0.19;
	float mask = step(inside_x, w) * step(bottom, roof) * step(roof - bottom, 1.0);
	if (mask > 0.0) {
		color = lit ? mix(vec3(0.019, 0.029, 0.056), vec3(0.034, 0.044, 0.079), 1.0 - bottom)
			: vec3(0.064, 0.075, 0.120);
		vec2 rows = vec2(uv.x * count * 4.0, uv.y * 15.0 + noise_id(id + 7.0));
		vec2 cell = fract(rows);
		float lamp = step(0.50, noise_id(dot(floor(rows), vec2(1.0, 73.0)) + seed));
		float pane = step(cell.x, 0.55) * step(cell.y, 0.23) * step(inside_x, w - 0.04);
		vec3 lamp_color = mix(vec3(0.65, 0.36, 0.16), vec3(0.17, 0.48, 0.56), step(0.48, h));
		color += lamp_color * pane * lamp * (lit ? 0.58 : 0.20);
	}
	return mask;
}

void fragment() {
	vec2 uv = UV;
	vec2 district = uv + vec2(district_offset, 0.0);
	vec2 p = district;
	// Glass is slightly streaked and hazy; light in the lower skyline is static.
	vec3 color = mix(vec3(0.055, 0.062, 0.112), vec3(0.16, 0.105, 0.20), uv.y);
	tower(district + vec2(0.016, -0.08), 24.0, 140.0, false, color);
	float front = tower(district + vec2(0.004, 0.0), 16.0, 63.0, true, color);
	float band = (1.0 - smoothstep(0.001, 0.014, abs(uv.y - 0.70)));
	color += vec3(0.16, 0.03, 0.10) * band * front
		* step(0.62, noise_id(floor(district.x * 16.0) + 66.0));

	// Fine, low-contrast streaks move continuously; there is no strobe.
	p.x += p.y * 0.045;
	float lane = floor(p.x * 100.0);
	float offset = noise_id(lane + 17.0);
	float drop = fract(p.y * 2.2 - TIME * (0.28 + offset * 0.13) + offset * 8.0);
	float streak = (1.0 - smoothstep(0.0, 0.07, abs(fract(p.x * 100.0) - 0.5)));
	streak *= smoothstep(0.04, 0.12, drop) * (1.0 - smoothstep(0.13, 0.28, drop));
	color += vec3(0.085, 0.13, 0.17) * streak * step(0.40, offset);
	color *= mix(0.76, 1.0, smoothstep(0.0, 0.14, min(uv.y, 1.0 - uv.y)));
	ALBEDO = color;
}
