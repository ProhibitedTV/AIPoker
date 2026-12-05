extends Node3D
## Display-only rotor and ball. The feed alone determines the final pocket.
const WHEEL := [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const RED := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const LOCATION := Vector3(7.94, 0, 0.87)
var rotor: Node3D
var ball: MeshInstance3D
var result: Label3D
var pick_label: Label3D
var active := false
var spin_at := -1
var landed := -1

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
	var rim := TorusMesh.new()
	rim.inner_radius = 0.68
	rim.outer_radius = 0.71
	rim.rings = 48
	rim.ring_segments = 8
	_mesh(self, rim, Vector3(0,0.982,0), brass)
	var sphere := SphereMesh.new()
	sphere.radius = 0.032
	sphere.height = 0.064
	sphere.radial_segments = 16
	sphere.rings = 8
	ball = _mesh(self, sphere, Vector3.ZERO, ivory)
	ball.hide()
	pick_label = _label(self, "", Vector3(0,1.013,0.70), 0.0010)
	result = _label(self, "", Vector3(0,1.065,-0.10), 0.0019)
	clear()

func clear() -> void:
	if not active and pick_label.text == "SINGLE ZERO":
		return
	active = false
	spin_at = -1
	landed = -1
	rotor.rotation.y = 0.0
	ball.hide()
	result.text = ""
	pick_label.text = "SINGLE ZERO"

func present(frame: Dictionary, now: int) -> String:
	active = true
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
		if not valid_pick or number not in WHEEL or frame.get("color") != color or not (delta is int or delta is float) or not is_finite(float(delta)) or floor(float(delta)) != delta or int(delta) not in [-10, 10, 350] or note not in ["win", "loss"] or (note == "win") != (delta > 0):
			landed = -1
			ball.hide()
			result.text = "UNAVAILABLE"
			return "RESULT UNAVAILABLE"
		landed = number
		rotor.rotation.y = -float(WHEEL.find(number)) * TAU / WHEEL.size()
		ball.position = Vector3(0,1.065,0.48)
		ball.show()
		result.text = "%d / %s" % [number, color.to_upper()]
		return "%s / %s / %+d CHIPS" % [result.text, note.to_upper(), int(delta)]
	landed = -1
	result.text = ""
	if frame.get("note") == "spin":
		if spin_at < 0:
			spin_at = now
		var t := maxf(0.0, float(now - spin_at) / 1000.0)
		rotor.rotation.y = -t * 2.3
		ball.position = Vector3(sin(t * 6.1)*0.64, 1.04, cos(t * 6.1)*0.64)
		ball.show()
		return "WHEEL IN MOTION"
	spin_at = -1
	ball.hide()
	rotor.rotation.y = 0.0
	return pick_label.text
