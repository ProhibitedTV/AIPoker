extends Node3D
## Shared dice pit: engine-published dice only, no presentation RNG.
const Shell = preload("res://machined_shell.gd")
const LOCATION := Vector3(5.0, 0, 20.9)
const PIPS := [[], [4], [0,8], [0,4,8], [0,2,6,8], [0,2,4,6,8], [0,2,3,5,6,8]]
var dice: Array[MeshInstance3D] = []
var pips: Array[Array] = []
var shown: Array[int] = [0,0,0]
var shutter: MeshInstance3D
var title: Label3D
var status: Label3D
var cue: Label3D
var active := false
var roll_at := -1

func _mat(hex: String, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = 0.42
	return m

func _mesh(parent: Node3D, shape: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	return _mesh(self, Shell.chamfered(size, 0.012), at, material)

func _label(at: Vector3, size: float, color: Color) -> Label3D:
	var node := Label3D.new()
	node.position = at
	node.rotation_degrees.x = -90
	node.font_size = 64
	node.pixel_size = size
	node.modulate = color
	node.outline_size = 4
	add_child(node)
	return node

func _ready() -> void:
	var shell := _mat("#252d40", 0.55)
	var rim := _mat("#bd9365", 0.65)
	var felt := _mat("#245450")
	var ivory := _mat("#eadccb")
	var ink := _mat("#111827")
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box(Vector3(0,0.39,0), Vector3(1.20,0.78,0.70), shell)
	_box(Vector3(0,0.83,0), Vector3(2.15,0.14,1.15), rim)
	_box(Vector3(0,0.911,0), Vector3(1.98,0.035,0.99), felt)
	for x in [-1.02,1.02]:
		_box(Vector3(x,1.00,0), Vector3(0.08,0.15,1.08), shell)
	for z in [-0.54,0.54]:
		_box(Vector3(0,1.00,z), Vector3(2.13,0.15,0.08), shell)
	title = _label(Vector3(0,0.95,-0.39), 0.0022, Color("#a8f6ff"))
	status = _label(Vector3(0,0.95,0.22), 0.0017, Color("#fff0c6"))
	cue = _label(Vector3(0,0.95,0.35), 0.0010, Color("#b0e2dc"))
	var chamber := CylinderMesh.new()
	chamber.top_radius = 0.20
	chamber.bottom_radius = 0.28
	chamber.height = 0.22
	chamber.radial_segments = 32
	shutter = _mesh(self, chamber, Vector3(0,1.05,0), shell)
	var cube := Shell.chamfered(Vector3(0.14,0.14,0.14), 0.014)
	var dot := CylinderMesh.new()
	dot.top_radius = 0.012
	dot.bottom_radius = 0.012
	dot.height = 0.002
	dot.radial_segments = 12
	for i in range(3):
		var die := _mesh(self, cube, Vector3((i-1)*0.19,1.0,0), ivory)
		dice.append(die)
		var dots: Array[MeshInstance3D] = []
		for j in range(9):
			dots.append(_mesh(die, dot, Vector3((j%3-1)*0.041,0.071,(floori(float(j)/3.0)-1)*0.041), ink))
		pips.append(dots)
	clear()

func _faces(raw: Variant, count: int) -> bool:
	var valid: bool = raw is Array and raw.size() == count
	if valid:
		for value in raw:
			if not (value is int or value is float) or not is_finite(float(value)) or value < 1 or value > 6 or floor(float(value)) != value:
				valid = false
				break
	for i in range(3):
		shown[i] = int(raw[i]) if valid and i < count else 0
		dice[i].visible = shown[i] > 0
		dice[i].position.x = (i-(count-1)*0.5)*0.19
		for j in range(9):
			pips[i][j].visible = j in PIPS[shown[i]]
	return valid

func clear() -> void:
	active = false
	roll_at = -1
	_faces(null, 3)
	shutter.hide()
	title.text = "RAINLINE DICE PIT"
	status.text = ""
	status.position = Vector3(0,0.95,0.22)
	status.pixel_size = 0.0017
	cue.text = ""

func present(frame: Dictionary, now: int) -> String:
	active = true
	var is_craps: bool = frame.get("game") == "craps"
	var count := 2 if is_craps else 3
	var note := str(frame.get("note", ""))
	var pick := str(frame.get("pick", ""))
	title.text = "CRAPS" if is_craps else "SIC BO"
	var point: Variant = frame.get("point")
	var point_copy := "COME-OUT"
	if is_craps and (point is int or point is float) and is_finite(float(point)) and floor(float(point)) == point and int(point) in [4,5,6,8,9,10]:
		point_copy = "POINT %d" % int(point)
	cue.text = ("PASS LINE / " + point_copy) if is_craps else "PICK " + pick.to_upper()
	if note in ["pick", "roll"]:
		_faces(null, count)
		shutter.visible = note == "roll"
		if note == "roll":
			if roll_at < 0:
				roll_at = now
			shutter.rotation.y = float(now-roll_at)*0.006
			shutter.position.y = 1.05 + 0.035*sin(float(now-roll_at)*0.018)
		# Put the rolling caption beside the opaque chamber, not underneath it.
		status.position = Vector3(0.59,0.95,0.07) if note == "roll" else Vector3(0,0.95,0.22)
		status.pixel_size = 0.0011 if note == "roll" else 0.0017
		status.text = "DICE IN MOTION" if note == "roll" else "READY"
		return status.text + " / " + cue.text
	roll_at = -1
	shutter.hide()
	status.position = Vector3(0,0.95,0.22)
	status.pixel_size = 0.0017
	var valid := _faces(frame.get("dice"), count)
	var total := 0
	for face in shown:
		total += face
	var wire_total: Variant = frame.get("total")
	if not valid or not (wire_total is int or wire_total is float) or wire_total != total:
		_faces(null, count)
		status.text = "RESULT UNAVAILABLE"
		return status.text
	status.text = "%d" % total
	if frame.get("settled") == true:
		var delta: Variant = frame.get("delta")
		if not (delta is int or delta is float) or not is_finite(float(delta)) or floor(float(delta)) != delta or int(delta) not in [-10,0,10] or note not in ["win","loss","void"]:
			_faces(null, count)
			status.text = "RESULT UNAVAILABLE"
			return status.text
		var word: String = {"win":"WIN","loss":"LOSS","void":"ROUND VOID"}[note]
		status.text += " / " + word
		return status.text + " / %+d CHIPS" % int(delta)
	return status.text + " / " + cue.text
