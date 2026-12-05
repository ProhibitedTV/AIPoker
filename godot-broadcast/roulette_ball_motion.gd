extends RefCounted
## Fixed-step, display-only trajectory. Roulette's Python rules own the pocket.
## The known result is used only for the brief wheel-relative final capture.

const DT := 1.0 / 240.0
const TRACK_RADIUS := 0.669
const POCKET_RADIUS := 0.438
const BALL_RADIUS := 0.024
const INITIAL_OMEGA := 8.8
const TRACK_DRAG := 0.224
const RELEASE_OMEGA := 2.65
const ROTOR_INITIAL_OMEGA := 2.7
const ROTOR_DRAG := 0.20
const SPIN_SECONDS := 6.65
const DEFLECTOR_RADIUS := 0.596
const DEFLECTOR_COUNT := 8
const DEFLECTOR_PHASE := PI / 8.0
const CAPTURE_SECONDS := 1.25

var theta := 0.0
var radius := TRACK_RADIUS
var omega := INITIAL_OMEGA
var rim_turns := 0.0
var inward := 0.0
var lift := 0.0
var upward := 0.0
var dropped := false
var lower_race := false
var contacts := 0
var last_contact_step := -240
var ticks := 0
var rotor_start := 0.0
var capture_start := -1.0
var capture_angle := 0.0
var capture_radius := 0.0
var capture_lift := 0.0
var capture_error := 0.0
var capture_speed := 0.0
var capture_inward := 0.0

static func floor_y(r: float) -> float:
	return lerpf(1.032, 1.063, smoothstep(0.551, 0.688, r))

func reset(seed: int) -> void:
	theta = fposmod(seed * 2.39996323, TAU)
	rotor_start = fposmod(seed * 0.619, TAU)
	radius = TRACK_RADIUS
	omega = INITIAL_OMEGA
	rim_turns = 0.0
	inward = 0.0
	lift = 0.0
	upward = 0.0
	dropped = false
	lower_race = false
	contacts = 0
	last_contact_step = -240
	ticks = 0
	capture_start = -1.0

func rotor_angle(seconds: float) -> float:
	return rotor_start - (ROTOR_INITIAL_OMEGA / ROTOR_DRAG) * (1.0 - exp(-ROTOR_DRAG * seconds))

func advance(seconds: float) -> void:
	# Bound the initial catch-up. Late snapshots go straight to settled display.
	var count := mini(2880, int(floor(seconds / DT)))
	while ticks < count:
		_step()
		ticks += 1

func _step() -> void:
	if not dropped:
		omega *= exp(-TRACK_DRAG * DT)
		rim_turns += omega * DT / TAU
		if omega <= RELEASE_OMEGA:
			dropped = true
			inward = -0.085
	else:
		omega *= exp((-1.9 if lower_race else -0.55) * DT)
		inward += (-0.40 - inward * 1.15) * DT
		radius += inward * DT
		# Brass diamonds on the bowl redirect the ball and give it a short hop.
		var pitch := TAU / DEFLECTOR_COUNT
		var separation := absf(wrapf(theta - DEFLECTOR_PHASE, -pitch / 2.0, pitch / 2.0))
		if absf(radius - DEFLECTOR_RADIUS) < 0.037 and separation < 0.084 and lift < 0.025 and ticks - last_contact_step > 36:
			last_contact_step = ticks
			contacts += 1
			omega *= 0.72
			inward -= 0.09
			upward = 0.56
		# The inner ridge/ribs check the ball before it enters a signed-off pocket.
		if radius < 0.553:
			radius = 0.553
			inward = maxf(0.016, absf(inward) * 0.29)
			if not lower_race:
				lower_race = true
				omega *= 0.66
				upward = 0.38
		if lift > 0.0 or upward > 0.0:
			upward -= 9.81 * DT
			lift += upward * DT
			if lift < 0.0:
				lift = 0.0
				upward = -upward * 0.27 if upward < -0.20 else 0.0
	theta += omega * DT

func begin_capture(seconds: float, pocket_angle: float) -> void:
	advance(seconds)
	capture_start = seconds
	capture_angle = pocket_angle
	capture_radius = radius
	capture_lift = lift
	var rotor_speed := -ROTOR_INITIAL_OMEGA * exp(-ROTOR_DRAG * seconds)
	capture_speed = omega - rotor_speed
	capture_error = wrapf(theta - rotor_angle(seconds) - pocket_angle, -PI, PI)
	capture_inward = minf(inward, 0.0)

func landed(seconds: float) -> bool:
	return capture_start >= 0.0 and seconds >= capture_start + CAPTURE_SECONDS

func position_at(seconds: float) -> Vector3:
	var r := radius
	var angle := theta
	var bounce := lift
	if capture_start >= 0.0:
		var u := clampf((seconds - capture_start) / CAPTURE_SECONDS, 0.0, 1.0)
		var u2 := u * u
		var keep := (2.0 * u - 3.0) * u2 + 1.0
		var tangent := u * (1.0 - u) * (1.0 - u)
		angle = rotor_angle(seconds) + capture_angle + capture_error * keep + capture_speed * CAPTURE_SECONDS * tangent
		r = lerpf(capture_radius, POCKET_RADIUS, 1.0 - keep) + capture_inward * CAPTURE_SECONDS * tangent
		r = maxf(POCKET_RADIUS, r)
		# Brief, damped hops over the pocket rim before it pins to the rotor.
		bounce = capture_lift * keep + 0.024 * absf(sin(u * TAU * 1.5)) * (1.0 - u) * u
	return Vector3(sin(angle) * r, floor_y(r) + BALL_RADIUS + bounce, cos(angle) * r)

static func smoke() -> void:
	var hit_count := 0
	var bounced := false
	for seed in range(37):
		var ball_motion := load("res://roulette_ball_motion.gd").new() as RefCounted
		ball_motion.reset(seed)
		var first: float = ball_motion.theta
		var start_rotor: float = ball_motion.rotor_angle(0.0)
		ball_motion.advance(0.5)
		assert(ball_motion.theta > first and ball_motion.rotor_angle(0.5) < start_rotor)
		assert(is_equal_approx(ball_motion.radius, TRACK_RADIUS) and ball_motion.omega < INITIAL_OMEGA)
		for ms in range(510, int(SPIN_SECONDS * 1000.0) + 1, 10):
			ball_motion.advance(ms / 1000.0)
			bounced = bounced or ball_motion.lift > 0.006
		assert(ball_motion.dropped and ball_motion.radius < TRACK_RADIUS - 0.07)
		assert(ball_motion.rim_turns >= 4.0 and ball_motion.rim_turns < 5.0)
		assert(start_rotor - ball_motion.rotor_angle(SPIN_SECONDS) >= TAU)
		hit_count += ball_motion.contacts
		var entry: Vector3 = ball_motion.position_at(SPIN_SECONDS)
		var target := seed * TAU / 37.0
		ball_motion.begin_capture(SPIN_SECONDS, target)
		assert(entry.distance_to(ball_motion.position_at(SPIN_SECONDS)) < 0.0001)
		assert(not ball_motion.landed(SPIN_SECONDS + 0.25))
		var end := SPIN_SECONDS + CAPTURE_SECONDS + 0.10
		assert(ball_motion.landed(end))
		var finish: Vector3 = ball_motion.position_at(end)
		var relative := atan2(finish.x, finish.z) - float(ball_motion.rotor_angle(end))
		assert(absf(wrapf(relative - target, -PI, PI)) < 0.0001)
		assert(absf(Vector2(finish.x, finish.z).length() - POCKET_RADIUS) < 0.0001)
	assert(hit_count >= 10 and bounced)
	print("ROULETTE MOTION SMOKE PASS: four full rim turns before drop, deflector contacts, and all 37 wheel-relative captures")
