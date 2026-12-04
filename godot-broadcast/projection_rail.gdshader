shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 rim_local;

void vertex() {
	rim_local = VERTEX;
}

void fragment() {
	float heading = atan(rim_local.z, rim_local.x);
	float seam = cos(heading * 6.0);
	float segments = smoothstep(-0.62, -0.44, seam);
	float y = abs(rim_local.y);
	float core = 1.0 - smoothstep(0.006, 0.013, y);
	float glow = 1.0 - smoothstep(0.005, 0.024, y);
	vec3 cyan = vec3(0.105, 0.70, 0.88);
	vec3 pink = vec3(0.85, 0.11, 0.49);
	vec3 spectrum = mix(cyan, pink, smoothstep(-0.55, 0.50, sin(heading + 0.34)));
	float vertical = step(0.47, length(rim_local.xz));
	ALBEDO = vec3(0.023, 0.040, 0.068) + spectrum * segments * vertical * (core * 0.80 + glow * 0.18);
}
