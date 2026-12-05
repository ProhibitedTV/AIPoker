shader_type spatial;

uniform int acting_seat = -1;
varying vec2 table_xz;

void vertex() {
	table_xz = VERTEX.xz;
}

float stroke(float value, float width) {
	return 1.0 - smoothstep(width, width + max(fwidth(value), 0.0005), abs(value));
}

float box_distance(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - half_size + radius;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

void fragment() {
	vec2 p = table_xz;
	vec2 meters = p * vec2(5.24, 2.69);
	float r = length(p);
	float theta = atan(p.y, p.x);
	vec3 teal = vec3(0.03, 0.55, 0.66);
	vec3 violet = vec3(0.54, 0.045, 0.36);
	vec3 cobalt = vec3(0.047, 0.25, 0.41);
	vec3 deck = mix(vec3(0.018, 0.035, 0.070), vec3(0.036, 0.072, 0.123), 1.0 - smoothstep(0.04, 0.50, r));

	// Derivative-faded grid and edge ticks stay stable in the wide angle.
	vec2 cells = meters * 8.0;
	float grid = max(stroke(fract(cells.x + 0.5) - 0.5, 0.022), stroke(fract(cells.y + 0.5) - 0.5, 0.022));
	grid *= 1.0 - smoothstep(0.11, 0.40, max(fwidth(cells.x), fwidth(cells.y)));
	float ring = stroke(r - 0.406, 0.0010) * 0.38 + stroke(r - 0.419, 0.0006) * 0.22;
	float ticks = stroke(sin(theta * 42.0), 0.13) * step(0.429, r) * (1.0 - step(0.438, r));
	float arc = stroke(r - 0.467, 0.0020) * smoothstep(-0.75, -0.53, cos(theta * 8.0));
	vec3 edge = mix(teal, violet, 0.5 + 0.5 * sin(theta));
	vec3 traces = cobalt * (grid * 0.095 + ring + ticks * 0.15) + edge * arc * 0.56;

	// Five card-sized witness marks share the real community-card centerline.
	float board_x = meters.x - clamp(round(meters.x / 0.27), -2.0, 2.0) * 0.27;
	float board = stroke(box_distance(vec2(board_x, meters.y), vec2(0.113, 0.155), 0.015), 0.0017);
	board *= smoothstep(0.047, 0.075, abs(board_x)) * smoothstep(0.072, 0.10, abs(meters.y));
	traces += teal * board * 0.42;

	// The house crest sits behind the board, never under a card rank.
	vec2 crest = meters - vec2(0.0, -0.47);
	float offset = crest.x + crest.y * 0.64;
	float bars = (1.0 - smoothstep(0.034, 0.039, abs(offset - 0.065)))
		+ (1.0 - smoothstep(0.034, 0.039, abs(offset + 0.065)));
	bars *= 1.0 - smoothstep(0.098, 0.104, abs(crest.y));
	traces += violet * bars * 0.45;
	traces += cobalt * stroke(length(crest * vec2(1.0, 1.25)) - 0.174, 0.0018) * 0.39;

	// Only the public acting-seat index colors a lane; no hole cards affect it.
	for (int i = 0; i < 4; i++) {
		float sx = i % 2 == 0 ? -1.0 : 1.0;
		float sz = i < 2 ? 1.0 : -1.0;
		vec2 bay = meters - vec2(sx * 1.018, sz * 0.807);
		float badge = stroke(bay.y - sz * 0.203, 0.005) * (1.0 - smoothstep(0.20, 0.24, abs(bay.x)));
		float sides = stroke(abs(bay.x) - 0.226, 0.004)
			* smoothstep(0.123, 0.135, bay.y * sz) * (1.0 - smoothstep(0.200, 0.211, bay.y * sz));
		float gain = i == acting_seat ? 0.95 : 0.22;
		traces += (i == acting_seat ? teal : cobalt) * max(badge, sides) * gain;
	}

	// Subpixel fibres fade out in the wide shot rather than sparkling on stream.
	vec2 fibres = meters * 720.0;
	float filter_width = max(fwidth(fibres.x), fwidth(fibres.y));
	float weave = sin(fibres.x*3.14159)*sin(fibres.y*3.14159);
	weave *= 1.0-smoothstep(0.35,1.25,filter_width);
	float nap = sin(meters.x*43.0+sin(meters.y*31.0))*sin(meters.y*57.0);
	float contact = smoothstep(0.34,0.46,r)*(1.0-smoothstep(0.46,0.49,r));
	ALBEDO = deck * (1.34 + nap*0.035 + weave*0.10 + contact*0.12) + traces * 0.06;
	EMISSION = traces * 0.34;
	ROUGHNESS = clamp(0.91 + weave*0.04 - contact*0.08,0.75,1.0);
	METALLIC = 0.0;
}
