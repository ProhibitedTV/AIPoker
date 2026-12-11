extends SceneTree
## Standalone authoritative throw. One seed controls launch conditions only.
## Sampled transforms are replayed by the spectator; resting normals decide faces.
const NORMALS := [Vector3.UP, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.DOWN]
const DICE_EDGE := 0.14
const PHYSICS_HZ := 120
const SAMPLE_STEPS := 4
const FLOOR_Y := 0.9285
const WALL_X := 1.02
var bodies: Array[RigidBody3D] = []
var contacted_far: Dictionary = {}
var output_path := ""

func _initialize() -> void:
	call_deferred("_run")

func _collider(parent: CollisionObject3D, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	parent.add_child(collider)

func _rail(at: Vector3, size: Vector3, rebound: float = 0.14) -> StaticBody3D:
	var rail := StaticBody3D.new()
	rail.position = at
	var material := PhysicsMaterial.new()
	material.bounce = rebound
	material.friction = 0.82
	rail.physics_material_override = material
	_collider(rail, size)
	root.add_child(rail)
	return rail

func _far_contact(body: Node, wall: StaticBody3D, die_id: int) -> void:
	if body == wall:
		contacted_far[die_id] = true

func _die(i: int, n: int, craps: bool, release: RandomNumberGenerator, far: StaticBody3D) -> void:
	var body := RigidBody3D.new()
	body.mass = 0.032
	body.gravity_scale = 1.0
	body.linear_damp = 0.18
	body.angular_damp = 0.30
	body.continuous_cd = true
	body.max_contacts_reported = 8
	body.contact_monitor = true
	var start_x := -0.76 if craps else (-0.24 if i < 2 else 0.21)
	var start_z := (i-(n-1)*0.5)*0.235 if craps else [-0.17,0.17,0.0][i] as float
	# A lower, shallower Sic Bo release gives the dice time to tumble
	# instead of immediately losing spin against the compact shaker lid.
	var release_y := 1.25 if craps else 1.20
	body.position = Vector3(start_x, release_y + release.randf_range(0.0, 0.038),
		start_z + release.randf_range(-0.018, 0.018))
	# Uniform random orientation, not a target face or a linear interpolation.
	var u := release.randf()
	var a := TAU * release.randf()
	var b := TAU * release.randf()
	body.quaternion = Quaternion(sqrt(1.0-u)*sin(a),sqrt(1.0-u)*cos(a),sqrt(u)*sin(b),sqrt(u)*cos(b))
	var material := PhysicsMaterial.new()
	material.friction = 0.67
	material.bounce = 0.28
	body.physics_material_override = material
	_collider(body, Vector3.ONE * DICE_EDGE)
	root.add_child(body)
	body.body_entered.connect(_far_contact.bind(far, body.get_instance_id()))
	body.linear_velocity = Vector3(release.randf_range(4.35, 4.95) if craps else release.randf_range(1.10, 2.45) * (1 if i < 2 else -1),
		release.randf_range(0.57,0.86) if craps else release.randf_range(0.75,1.05),
		release.randf_range(-0.37,0.37))
	var axis := Vector3(release.randf_range(-1,1),release.randf_range(-1,1),release.randf_range(-1,1))
	if axis.length_squared() < 0.001:
		axis = Vector3.FORWARD
	# Keep the full-table craps throw unchanged.
	var spin := release.randf_range(19,36) if craps else release.randf_range(34,47)
	body.angular_velocity = axis.normalized() * spin
	bodies.append(body)

func _sample() -> Array:
	var poses: Array = []
	for die in bodies:
		var p := die.position
		var q := die.quaternion
		poses.append([snappedf(p.x,0.0001),snappedf(p.y,0.0001),snappedf(p.z,0.0001),
			snappedf(q.x,0.0001),snappedf(q.y,0.0001),snappedf(q.z,0.0001),snappedf(q.w,0.0001)])
	return poses

func _resting_face(die: RigidBody3D, craps: bool) -> int:
	var low := FLOOR_Y + DICE_EDGE * 0.5
	if absf(die.position.y - low) > 0.018 or absf(die.position.x) > (0.95 if craps else 0.44) or absf(die.position.z) > (0.47 if craps else 0.32):
		return 0
	var alignment := 0.96
	var face := 0
	for i in range(NORMALS.size()):
		var score: float = (die.basis * NORMALS[i]).dot(Vector3.UP)
		if score > alignment:
			alignment = score
			face = i + 1
	return face

func _emit_result(payload: Dictionary, code: int = 0) -> void:
	var json := JSON.stringify(payload)
	if not output_path.is_empty():
		var file := FileAccess.open(output_path, FileAccess.WRITE)
		if file == null:
			quit(3)
			return
		file.store_string(json)
		file.close()
	else:
		print("RAINLINE_DICE_RESULT " + json)
	quit(code)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [2,3] or not args[0] in ["craps","sic_bo"] or not args[1].is_valid_int():
		_emit_result({"status":"invalid_arguments"}, 2)
		return
	if args.size() == 3:
		output_path = args[2]
	Engine.physics_ticks_per_second = PHYSICS_HZ
	var craps := args[0] == "craps"
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args[1])
	_rail(Vector3(0,FLOOR_Y-0.05,0),Vector3(2.10,0.1,1.12))
	# The compact Sic Bo shaker has its own walls and lid. Craps uses
	# the full felt and must actually contact the far rail before reading.
	var wall_x := WALL_X if craps else 0.49
	var wall_z := 0.54 if craps else 0.375
	var far := _rail(Vector3(wall_x,1.18,0),Vector3(0.08,0.50,wall_z*2.1),0.18)
	_rail(Vector3(-wall_x,1.18,0),Vector3(0.08,0.50,wall_z*2.1),0.18)
	for z in [-wall_z,wall_z]:
		_rail(Vector3(0,1.18,z),Vector3(wall_x*2.1,0.50,0.08),0.18)
	if not craps:
		_rail(Vector3(0,1.48,0),Vector3(0.98,0.06,0.75),0.12)
	var count := 2 if craps else 3
	for i in range(count):
		_die(i,count,craps,rng,far)
	var frames: Array = [_sample()]
	var still := 0
	for step in range(1, MAX_SECONDS*PHYSICS_HZ+1):
		await physics_frame
		if step % SAMPLE_STEPS == 0:
			frames.append(_sample())
		var slow := true
		for die in bodies:
			if die.linear_velocity.length_squared() > 0.0016 or die.angular_velocity.length_squared() > 0.10:
				slow = false
		still = still + 1 if slow else 0
		if step >= PHYSICS_HZ and still >= 22:
			var faces: Array[int] = []
			for die in bodies:
				var face := _resting_face(die, craps)
				if face == 0 or (craps and not contacted_far.has(die.get_instance_id())):
					_emit_result({"status":"no_roll","frames":frames,"step_ms":1000.0*SAMPLE_STEPS/PHYSICS_HZ})
					return
				faces.append(face)
			frames.append(_sample())
			_emit_result({"status":"settled","faces":faces,"frames":frames,"step_ms":1000.0*SAMPLE_STEPS/PHYSICS_HZ})
			return
	_emit_result({"status":"no_roll","frames":frames,"step_ms":1000.0*SAMPLE_STEPS/PHYSICS_HZ})

const MAX_SECONDS := 5
