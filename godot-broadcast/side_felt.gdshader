shader_type spatial;

uniform vec2 felt_span = vec2(1.128, 0.539);
uniform vec4 cloth : source_color = vec4(0.12, 0.29, 0.24, 1.0);
uniform bool baccarat = false;
varying vec2 table_xz;

void vertex() {
	table_xz = VERTEX.xz;
}

float stroke(float d, float half_width) {
	return 1.0 - smoothstep(half_width, half_width + clamp(fwidth(d), 0.0007, 0.019), abs(d));
}

float rounded_rect(vec2 p, vec2 half_extent, float r) {
	vec2 q = abs(p) - half_extent + r;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 at = table_xz * felt_span;
	float edge = length(table_xz);
	// Only the top face is printed, and the narrow border remains inside the seam.
	float upper = step(0.8, dot(normalize(NORMAL), normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz)));
	float frame = stroke(edge - 0.930, 0.0032) * 0.7 + stroke(edge - 0.902, 0.0018) * 0.4;
	vec3 ink = vec3(0.75, 0.61, 0.36);
	vec3 paint = ink * frame * 0.43;
	float lane = stroke(rounded_rect(at - vec2(0.0, 0.115), vec2(0.70, 0.085), 0.023), 0.0032);
	lane += stroke(rounded_rect(at - vec2(0.0, -0.105), vec2(0.70, 0.085), 0.023), 0.0032);
	paint += ink * lane * 0.50;

	if (baccarat) {
		for (int i = -1; i <= 1; i++) {
			vec2 center = vec2(float(i) * 0.49, 0.32);
			float box = rounded_rect(at - center, vec2(0.223, 0.076), 0.018);
			vec3 tint = i == -1 ? vec3(0.29, 0.61, 0.85) : (i == 1 ? vec3(0.88, 0.35, 0.43) : vec3(0.65, 0.47, 0.73));
			paint += tint * (stroke(box, 0.0044) * 0.62 + (1.0 - smoothstep(-0.005, 0.003, box)) * 0.12);
		}
	} else {
		for (int i = 0; i < 4; i++) {
			float x = (float(i) - 1.5) * 0.46;
			float z = (i == 0 || i == 3) ? 0.295 : 0.363;
			float d = length((at - vec2(x, z)) * vec2(1.0, 1.22)) - 0.078;
			paint += ink * (stroke(d, 0.0039) * 0.67 + stroke(d + 0.012, 0.0012) * 0.25);
		}
	}

	float threads = sin(at.x * 1800.0) * sin(at.y * 1850.0);
	float detail = 1.0 - smoothstep(0.15, 1.0, max(fwidth(at.x), fwidth(at.y)) * 1850.0);
	ALBEDO = cloth.rgb * (1.0 + threads * detail * 0.026) + paint * upper;
	EMISSION = paint * upper * 0.13;
	ROUGHNESS = 0.91;
}
