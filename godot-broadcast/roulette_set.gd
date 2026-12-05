extends Node3D
## Display-only rotor and ball. The feed alone determines the final pocket.
const Motion = preload("res://roulette_ball_motion.gd")
const WHEEL := [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const RED := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const LOCATION := Vector3(7.0, 0, 18.0)
var rotor: Node3D
var ball: MeshInstance3D
var result: Label3D
var pick_label: Label3D
var active := false
var spin_at := -1
var spin_offset_ms := 0.0
var spin_anchored := false
var landed := -1
var spin_identity := ""
var settling_number := -1
var motion := Motion.new()

func _material(hex: String, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = 0.36
	return m

func _mesh(parent: Node3D, shape: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = mat
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _disk(parent: Node3D, radius: float, height: float, y: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 64
	_mesh(parent, mesh, Vector3(0,y,0), mat)

func _bowl(mat: StandardMaterial3D) -> void:
	# Visible stationary slope shares exactly the same radial profile used by the roll.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(96):
		var a := i * TAU / 96.0
		var b := (i + 1) * TAU / 96.0
		var radii := [0.553, 0.59, 0.62, 0.65, 0.69]
		for j in range(radii.size() - 1):
			var inner: float = radii[j]
			var outer: float = radii[j + 1]
			var inner_a := Vector3(sin(a)*inner, Motion.floor_y(inner), cos(a)*inner)
			var inner_b := Vector3(sin(b)*inner, Motion.floor_y(inner), cos(b)*inner)
			var outer_a := Vector3(sin(a)*outer, Motion.floor_y(outer), cos(a)*outer)
			var outer_b := Vector3(sin(b)*outer, Motion.floor_y(outer), cos(b)*outer)
			for vertex in [inner_a, inner_b, outer_a, outer_a, inner_b, outer_b]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	_mesh(self, surface.commit(), Vector3.ZERO, mat)

func _deflectors(mat: StandardMaterial3D) -> void:
	var diamond := BoxMesh.new()
	diamond.size = Vector3(0.058, 0.017, 0.039)
	for i in range(Motion.DEFLECTOR_COUNT):
		var angle := Motion.DEFLECTOR_PHASE + i * TAU / Motion.DEFLECTOR_COUNT
		var r := Motion.DEFLECTOR_RADIUS
		var node := _mesh(self, diamond,
			Vector3(sin(angle) * r, Motion.floor_y(r) + 0.005, cos(angle) * r), mat)
		node.rotation.y = angle + PI / 4.0

func _label(parent: Node3D, value: String, at: Vector3, size: float) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.position = at
	label.rotation_degrees.x = -90.0
	label.font_size = 64
	label.pixel_size = size
	label.outline_size = 5
	label.modulate = Color("#fff2d2")
	parent.add_child(label)
	return label

func _ready() -> void:
	var black := _material("#151e2c", 0.45)
	var brass := _material("#b78e59", 0.7)
	var red := _material("#8c2944")
	var green := _material("#287d66")
	var ivory := _material("#f6eed8")
	var bowl := _material("#242f3e", 0.48)
	_disk(self, 0.46, 0.74, 0.37, black)
	_disk(self, 0.80, 0.15, 0.81, black)
	_disk(self, 0.78, 0.06, 0.91, brass)
	_disk(self, 0.72, 0.03, 0.956, black)
	rotor = Node3D.new()
	add_child(rotor)
	_disk(rotor, 0.56, 0.06, 0.978, brass)
	_disk(rotor, 0.38, 0.09, 1.005, black)
	_disk(rotor, 0.10, 0.14, 1.10, brass)
	var tile := BoxMesh.new()
	tile.size = Vector3(0.079, 0.022, 0.155)
	for i in range(WHEEL.size()):
		var angle := float(i) * TAU / WHEEL.size()
		var n: int = WHEEL[i]
		var pos := Vector3(sin(angle)*0.48, 1.021, cos(angle)*0.48)
		var pocket := _mesh(rotor, tile, pos, green if n == 0 else red if n in RED else black)
		pocket.rotation.y = angle
		var glyph := _label(rotor, str(n), pos + Vector3(0,0.014,0), 0.00055)
		glyph.rotation.y = angle
	_bowl(bowl)
	_deflectors(brass)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.68
	rim.outer_radius = 0.71
	rim.rings = 48
	rim.ring_segments = 8
	_mesh(self, rim, Vector3(0,1.056,0), brass)
	var sphere := SphereMesh.new()
	sphere.radius = Motion.BALL_RADIUS
	sphere.height = 2.0 * Motion.BALL_RADIUS
	sphere.radial_segments = 16
	sphere.rings = 8
	ball = _mesh(self, sphere, Vector3.ZERO, ivory)
	ball.hide()
	pick_label = _label(self, "", Vector3(0,1.013,0.70), 0.0010)
	result = _label(self, "", Vector3(0,1.065,0.26), 0.0019)
	clear()

func clear() -> void:
	if not active and pick_label.text == "SINGLE ZERO":
		return
	active = false
	spin_at = -1
	spin_identity = ""
	settling_number = -1
	landed = -1
	rotor.rotation.y = 0.0
	ball.hide()
	result.text = ""
	pick_label.text = "SINGLE ZERO"

func _elapsed(now: int) -> float:
	return maxf(0.0, (float(now - spin_at) + spin_offset_ms) / 1000.0)

func _anchor_spin(frame: Dictionary, now: int) -> void:
	spin_at = now
	spin_anchored = false
	spin_offset_ms = 0.0
	var stamp: Variant = frame.get("spin_started_ms")
	if not (stamp is int or stamp is float) or not is_finite(float(stamp)) or stamp <= 0:
		return
	var age := Time.get_unix_time_from_system() * 1000.0 - float(stamp)
	if age < -250.0 or age > (Motion.SPIN_SECONDS + 2.0) * 1000.0:
		return
	# Wall time only anchors the first observed snapshot. Later NTP adjustments
	# must not make the ball jump backward or re-start on a repeated poll.
	spin_offset_ms = maxf(0.0, age)
	spin_anchored = true

func present(frame: Dictionary, now: int) -> String:
	active = true
	var identity := "%d:%d" % [int(frame.get("hand", -1)), int(frame.get("seat", -1))]
	if identity != spin_identity:
		spin_identity = identity
		spin_at = -1
		landed = -1
		settling_number = -1
		motion.reset(absi(identity.hash() % 10007))
	var pick := str(frame.get("pick", ""))
	var choices := ["red", "black", "even", "odd"]
	var valid_pick := pick in choices
	if pick.begins_with("number_"):
		var suffix := pick.trim_prefix("number_")
		valid_pick = suffix.is_valid_int() and suffix.to_int() in WHEEL and suffix == str(suffix.to_int())
	pick_label.text = "PICK " + pick.replace("number_", "#").to_upper() if valid_pick else "PICK UNKNOWN"
	if frame.get("settled") == true:
		var raw: Variant = frame.get("number")
		var number := int(raw) if (raw is int or raw is float) and is_finite(float(raw)) and raw >= 0 and raw <= 36 and floor(float(raw)) == raw else -1
		var color := "green" if number == 0 else "red" if number in RED else "black"
		var delta: Variant = frame.get("delta")
		var note := str(frame.get("note", ""))
		var expected_delta := -10
		if pick == "number_%d" % number:
			expected_delta = 350
		elif number > 0 and (pick == color or pick == ("even" if number % 2 == 0 else "odd")):
			expected_delta = 10
		if not valid_pick or number not in WHEEL or frame.get("color") != color or not (delta is int or delta is float) or not is_finite(float(delta)) or delta != expected_delta or note != ("win" if expected_delta > 0 else "loss") or (settling_number >= 0 and settling_number != number):
			landed = -1
			ball.hide()
			result.text = "UNAVAILABLE"
			return "RESULT UNAVAILABLE"
		var target := float(WHEEL.find(number)) * TAU / WHEEL.size()
		if spin_at >= 0:
			var elapsed := _elapsed(now)
			if motion.capture_start < 0.0:
				settling_number = number
				# Anchor to the wheel phase, not the HTTP response arrival.
				motion.begin_capture(minf(elapsed, Motion.SPIN_SECONDS) if spin_anchored else elapsed, target)
			rotor.rotation.y = motion.rotor_angle(elapsed)
			ball.position = motion.position_at(elapsed)
			ball.show()
			if not motion.landed(elapsed):
				return "BALL SETTLING"
		else:
			# Connecting to an already settled result must not replay a hidden spin.
			rotor.rotation.y = -target
			ball.position = Vector3(0, Motion.floor_y(Motion.POCKET_RADIUS) + Motion.BALL_RADIUS, Motion.POCKET_RADIUS)
			ball.show()
		landed = number
		result.text = "%d / %s" % [number, color.to_upper()]
		return "%s / %s / %+d CHIPS" % [result.text, note.to_upper(), int(delta)]
	landed = -1
	result.text = ""
	if frame.get("note") == "spin":
		if spin_at < 0:
			_anchor_spin(frame, now)
			settling_number = -1
			motion.reset(absi(identity.hash() % 10007))
		var t := _elapsed(now)
		if spin_anchored:
			t = minf(t, Motion.SPIN_SECONDS)
		motion.advance(t)
		rotor.rotation.y = motion.rotor_angle(t)
		ball.position = motion.position_at(t)
		ball.show()
		return "WHEEL IN MOTION"
	spin_at = -1
	settling_number = -1
	ball.hide()
	rotor.rotation.y = 0.0
	return pick_label.text
