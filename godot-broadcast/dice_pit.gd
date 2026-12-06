extends Node3D
## Shared dice pit: replay the exact solver poses, not a picked destination.
const Shell = preload("res://machined_shell.gd")
const LOCATION := Vector3(5.0, 0, 20.9)
const PIPS := [[], [4], [0,8], [0,4,8], [0,2,6,8], [0,2,4,6,8], [0,2,3,5,6,8]]
var dice: Array[MeshInstance3D] = []
const NORMALS := preload("res://physical_dice_throw.gd").NORMALS
var shooter: Node3D
var shaker: MeshInstance3D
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
		for value in range(1,7):
			var face := Node3D.new()
			face.quaternion = Quaternion(Vector3.UP, NORMALS[value-1])
			die.add_child(face)
			for j in PIPS[value]:
				_mesh(face, dot, Vector3((j%3-1)*0.041,0.071,(floori(float(j)/3.0)-1)*0.041), ink)
	shooter = Node3D.new()
	shooter.position = Vector3(-0.83,1.26,0)
	add_child(shooter)
	_mesh(shooter, Shell.chamfered(Vector3(0.23,0.063,0.49),0.014), Vector3(-0.16,0.01,0), rim)
	for z in [-0.27,0.0,0.27]:
		_mesh(shooter, Shell.chamfered(Vector3(0.16,0.052,0.042),0.012), Vector3(-0.02,0.026,z), shell)
	var glass := _mat("#92bec5")
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.13
	glass.roughness = 0.12
	shaker = _mesh(self,Shell.chamfered(Vector3(0.98,0.53,0.75),0.033),Vector3(0,1.20,0),glass)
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
		if shown[i] > 0:
			dice[i].position = Vector3((i-(count-1)*0.5)*0.19,0.9985,0)
			dice[i].quaternion = Quaternion(NORMALS[shown[i]-1],Vector3.UP)
	return valid

func _valid_pose(raw: Variant) -> bool:
	if not raw is Array or raw.size() != 7:
		return false
	for value in raw:
		if not (value is float or value is int) or not is_finite(float(value)) or absf(float(value)) > 10.0:
			return false
	var q := Quaternion(raw[3],raw[4],raw[5],raw[6])
	return absf(q.length_squared() - 1.0) < 0.01

func _poses(a: Variant, b: Variant, weight: float, count: int) -> bool:
	if not a is Array or not b is Array or a.size() != count or b.size() != count:
		return false
	for i in range(count):
		if not _valid_pose(a[i]) or not _valid_pose(b[i]):
			return false
	for i in range(3):
		dice[i].visible = i < count
		if i < count:
			var f: Array = a[i]
			var t: Array = b[i]
			var q := Quaternion(f[3],f[4],f[5],f[6]).normalized()
			var next := Quaternion(t[3],t[4],t[5],t[6]).normalized()
			dice[i].position = Vector3(f[0],f[1],f[2]).lerp(Vector3(t[0],t[1],t[2]),weight)
			dice[i].quaternion = q.slerp(next,weight)
	return true

func _play_motion(frame: Dictionary, now: int, count: int) -> bool:
	var motion: Variant = frame.get("motion")
	if not motion is Dictionary:
		return false
	var frames: Variant = motion.get("frames")
	var step: Variant = motion.get("step_ms")
	if not frames is Array or frames.size() < 2 or frames.size() > 152 or not (step is int or step is float) or not is_finite(float(step)) or absf(float(step)-1000.0/30.0) > 0.01:
		return false
	var started: Variant = frame.get("roll_started_ms")
	var elapsed := float(now-roll_at)
	if (started is int or started is float) and is_finite(float(started)) and started > 0:
		elapsed = Time.get_unix_time_from_system()*1000.0-float(started)
	var k := clampf(elapsed/float(step),0,frames.size()-1)
	if not _poses(frames[floori(k)],frames[mini(floori(k)+1,frames.size()-1)],fmod(k,1.0),count):
		return false
	shooter.visible = count == 2 and elapsed < 440.0
	shooter.position.x = -0.83 - 0.33*smoothstep(0,440,elapsed)
	shaker.visible = count == 3
	return true

func clear() -> void:
	active = false
	roll_at = -1
	_faces(null, 3)
	shutter.hide()
	shooter.hide()
	shaker.hide()
	title.text = "RAINLINE DICE PIT"
	status.text = ""
	cue.text = ""

static func _consistent_settlement(frame: Dictionary, note: String, expected: String) -> bool:
	if note != expected:
		return false
	var paying := expected in ["win","loss"]
	var settled: Variant = frame.get("settled")
	if not settled is bool or settled != paying:
		return false
	if not paying:
		return not frame.has("delta")
	var net: Variant = frame.get("delta")
	return (net is int or net is float) and net == (10 if expected == "win" else -10)

static func valid_result(frame: Dictionary, total: int, faces: Array[int]) -> bool:
	var note := str(frame.get("note", ""))
	var pick := str(frame.get("pick", ""))
	var expect := ""
	if frame.get("game") == "craps":
		if pick != "pass_line" or total < 2 or total > 12:
			return false
		var point: Variant = frame.get("point")
		if point == null:
			if total in [7,11]:
				expect = "win"
			elif total in [2,3,12]:
				expect = "loss"
			else:
				return false  # A point-making frame must contain the new point.
		elif not ((point is int or point is float) and is_finite(float(point)) and floor(float(point)) == point and int(point) in [4,5,6,8,9,10]):
			return false
		elif note == "point":
			if total != point:
				return false
			expect = "point"
		elif total == point:
			expect = "win"
		elif total == 7:
			expect = "loss"
		else:
			expect = "continue"
	elif frame.get("game") == "sic_bo":
		if pick not in ["small","big","even","odd"] or faces.size() != 3 or total < 3 or total > 18:
			return false
		var triple := faces[0] == faces[1] and faces[1] == faces[2]
		if frame.has("triple") and (not frame["triple"] is bool or frame["triple"] != triple):
			return false
		var wins := not triple and ((pick == "small" and total >= 4 and total <= 10)
			or (pick == "big" and total >= 11 and total <= 17)
			or pick == ("even" if total % 2 == 0 else "odd"))
		expect = "win" if wins else "loss"
	else:
		return false
	return _consistent_settlement(frame, note, expect)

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
	shooter.hide()
	shaker.hide()
	if note in ["no_roll","aborted"]:
		roll_at = -1
		_faces(null,count)
		shutter.hide()
		var invalid: Variant = frame.get("resting_poses")
		_poses(invalid,invalid,0,count)
		status.text = "NO ROLL / RETRYING" if note == "no_roll" else "ROUND ENDED / NO RESULT"
		return status.text
	if note in ["pick", "roll"]:
		_faces(null, count)
		shutter.visible = note == "roll"
		if note == "roll":
			if roll_at < 0:
				roll_at = now
			if _play_motion(frame, now, count):
				shutter.hide()
			elif frame.has("motion"):
				shutter.hide()
				status.text = "THROW REPLAY UNAVAILABLE"
				return status.text
			else:
				# Old deterministic fixtures retain their compatibility path.
				shutter.rotation.y = float(now-roll_at)*0.006
				shutter.position.y = 1.05 + 0.035*sin(float(now-roll_at)*0.018)
		status.text = ("PHYSICAL DICE IN MOTION" if frame.has("motion") else "DICE IN MOTION") if note == "roll" else "READY"
		return status.text + " / " + cue.text
	roll_at = -1
	shutter.hide()
	var valid := _faces(frame.get("dice"), count)
	var total := 0
	for face in shown:
		total += face
	var wire_total: Variant = frame.get("total")
	if not valid or not (wire_total is int or wire_total is float) or wire_total != total or not valid_result(frame,total,shown):
		_faces(null, count)
		status.text = "RESULT UNAVAILABLE"
		return status.text
	if frame.has("resting_poses"):
		var poses: Variant = frame["resting_poses"]
		if not _poses(poses,poses,0,count):
			_faces(null,count)
			status.text = "RESULT UNAVAILABLE"
			return status.text
		for i in range(count):
			if (dice[i].basis * NORMALS[shown[i]-1]).dot(Vector3.UP) < 0.95:
				_faces(null,count)
				status.text = "RESULT UNAVAILABLE"
				return status.text
	status.text = "%d" % total
	if frame.get("settled") == true:
		var delta: Variant = frame["delta"]
		var word := "WIN" if note == "win" else "LOSS"
		status.text += " / " + word
		return status.text + " / %+d CHIPS" % int(delta)
	return status.text + " / " + cue.text
