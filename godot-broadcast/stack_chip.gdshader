shader_type spatial;

uniform vec4 clay : source_color;
uniform vec4 ivory : source_color = vec4(0.86, 0.81, 0.70, 1.0);
uniform vec4 label : source_color = vec4(0.14, 0.15, 0.19, 1.0);
varying vec2 disc;

void vertex() {
	// Unit radius in the chip's own plane, continuous across cap and side.
	disc = VERTEX.xz / 0.043;
}

void fragment() {
	float radius = length(disc);
	float aa = max(fwidth(radius), 0.008);
	// Paired ivory inserts at each octant wrap over the edge of the chip.
	vec2 p = abs(disc);
	float axis = min(min(p.x, p.y), abs(p.x - p.y) * 0.7071);
	float stripe = abs(axis - 0.115 * radius);
	float width = max(fwidth(stripe), 0.008);
	float spots = (1.0 - smoothstep(0.045 - width, 0.045 + width, stripe))
			* smoothstep(0.72 - aa, 0.72 + aa, radius);
	vec3 face = mix(clay.rgb, ivory.rgb, spots);
	face = mix(label.rgb, face, smoothstep(0.57 - aa, 0.57 + aa, radius));
	float ring = 1.0 - smoothstep(0.018 - aa, 0.018 + aa, abs(radius - 0.60));
	float diamond = p.x + p.y;
	float stamp = 1.0 - smoothstep(0.045, 0.045 + fwidth(diamond), abs(diamond - 0.29));
	ALBEDO = mix(face, ivory.rgb, max(ring, stamp) * 0.86);
	ROUGHNESS = 0.71;
}
