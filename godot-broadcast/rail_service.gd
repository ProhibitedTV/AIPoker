extends Node3D
## A rail-side delivery stays in the aisle. Nothing touches the felt or chips.

const Machined = preload("res://machined_shell.gd")
const Finish = preload("res://surface_finish.gd")
const DOCK := Vector3(-3.34, 1.32, -2.44)
const START_ANGLE := -2.42
const DELIVERY_ANGLES := [2.46, 0.68, -2.46, -0.68]
const RADIUS := Vector2(3.04, 2.73)
const TABLE_REACH_MS := 1990
const RETURN_MS := 580
var tray: Node3D
var cup_token: MeshInstance3D
var seat_cups: Array[MeshInstance3D] = []
var last_served := -1

func _ready() -> void:
	var graphite := Finish.apply(_material("#302b35"),"metal")
	graphite.metallic = 0.67
	var pin := _material("#d291c4", 0.22)
	var bumper := Finish.apply(_material("#111722"),"rubber")
	bumper.metallic = 0.0
	bumper.roughness = 0.88
	tray = Node3D.new()
	add_child(tray)
	_cylinder(tray, Vector3.ZERO, 0.19, 0.04, graphite)
	_cylinder(tray, Vector3(0,0.022,0), 0.175, 0.010, bumper)
	_cylinder(tray, Vector3(0,-0.036,0), 0.11, 0.047, graphite)
	for side in [-1.0,1.0]:
		_cylinder(tray,Vector3(side*0.144,-0.028,0),0.034,0.048,bumper)
	_cylinder(tray, Vector3(0,-0.027,0), 0.139, 0.014, pin)
	for index in range(4):
		var tilt := float(index)*PI*0.5+PI*0.25
		var vane := MeshInstance3D.new()
		vane.mesh = Machined.chamfered(Vector3(0.078,0.032,0.037),0.009)
		vane.material_override = pin
		vane.position = Vector3(cos(tilt)*0.148,-0.029,sin(tilt)*0.148)
		vane.rotation.y = -tilt + PI*0.5
		vane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tray.add_child(vane)
	var cup_mat := _material("#718aa7", 0.18)
	cup_mat.roughness = 0.21
	cup_mat.clearcoat_enabled = true
	cup_mat.clearcoat = 0.8
	cup_token = _cylinder(tray, Vector3(0,0.061,0), 0.048, 0.087, cup_mat)
	for i in range(4):
		var destination := serving_point(i)
		_cylinder(self, Vector3(destination.x,0.36,destination.z), 0.042, 0.72, graphite)
		_cylinder(self, Vector3(destination.x,0.758,destination.z), 0.13, 0.036, graphite)
		_cylinder(self, Vector3(destination.x,0.783,destination.z), 0.104, 0.012, pin)
		var display := _cylinder(self, Vector3(destination.x,0.832,destination.z), 0.048, 0.087, cup_mat.duplicate())
		display.hide()
		seat_cups.append(display)
	tray.hide()

func serving_point(seat: int) -> Vector3:
	return _aisle(DELIVERY_ANGLES[seat])

func route(at: float, seat: int) -> Vector3:
	var t := clampf(at,0.0,1.0)
	if t < 0.20:
		return DOCK.lerp(_aisle(START_ANGLE), smoothstep(0.0,0.20,t))
	var bend := angle_difference(START_ANGLE, DELIVERY_ANGLES[seat])
	return _aisle(START_ANGLE + bend * smoothstep(0.20,1.0,t))

func update_service(seat: int, started: int, now: int, tint: Color) -> void:
	if seat < 0:
		tray.hide()
		return
	var elapsed := now - started
	if elapsed < TABLE_REACH_MS:
		var move := minf(1.0,float(elapsed)/float(TABLE_REACH_MS-320))
		tray.position = route(move, seat)
		tray.position.y -= 0.55 * smoothstep(float(TABLE_REACH_MS-320), float(TABLE_REACH_MS), float(elapsed))
		_color_cup(cup_token, tint)
		cup_token.show()
		tray.show()
		return
	if last_served >= 0 and last_served != seat:
		seat_cups[last_served].hide()
	last_served = seat
	_color_cup(seat_cups[seat], tint)
	seat_cups[seat].show()
	cup_token.hide()
	var retract := clampf(float(elapsed - TABLE_REACH_MS)/RETURN_MS,0.0,1.0)
	tray.position = serving_point(seat) + Vector3(0,-0.55 * (1.0-retract) + 0.35 * retract,0)
	tray.visible = retract < 1.0

func reset() -> void:
	tray.hide()
	for display in seat_cups:
		display.hide()
	last_served = -1

func _aisle(angle: float) -> Vector3:
	return Vector3(cos(angle)*RADIUS.x, DOCK.y, sin(angle)*RADIUS.y)

func _color_cup(mesh: MeshInstance3D, color: Color) -> void:
	var mat: StandardMaterial3D = mesh.material_override
	mat.albedo_color = color.darkened(0.25)
	mat.emission = color

func _material(tone: String, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tone)
	mat.roughness = 0.39
	mat.metallic = 0.29
	mat.emission_enabled = glow > 0.0
	mat.emission = Color(tone)
	mat.emission_energy_multiplier = glow
	return mat

func _cylinder(parent: Node3D, at: Vector3, radius: float, tall: float, mat: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = tall
	shape.radial_segments = 18
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = mat
	item.position = at
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item
