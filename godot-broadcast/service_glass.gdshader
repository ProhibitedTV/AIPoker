shader_type spatial;

uniform vec4 tint : source_color = vec4(0.44, 0.69, 0.77, 1.0);
uniform float glow = 0.16;

void fragment() {
	float drink = 1.0 - step(0.01, COLOR.r);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(COLOR.rgb * 0.64, tint.rgb * 0.60, drink);
	ROUGHNESS = 0.19;
	METALLIC = 0.22;
	EMISSION = tint.rgb * drink * glow + vec3(0.17, 0.21, 0.25) * edge;
}
