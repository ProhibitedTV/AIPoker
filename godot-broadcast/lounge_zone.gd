extends Node3D
## Static destination geometry. Actors do not change seats until the engine accepts a move.

const Shell = preload("res://machined_shell.gd")
const PORTAL := Vector3(-3.25, 0.0, 1.52)
const AISLE_CORNER := Vector3(-4.72, 0.0, 1.52)
const SEAT_X := [-6.40, -5.34]
const SEAT_Z := -0.72
const TABLE := Vector3(-5.87, 0.0, -0.81)
const CHAIR_PLAN := Vector2(0.78, 0.79)
const TABLE_PLAN := Vector2(0.34, 0.38)
const WALKER_RADIUS := 0.27
var approaches: Array[Marker3D] = []
var seats: Array[Marker3D] = []

func _ready() -> void:
	var graphite := _material("#1b202b", 0.44, 0.58)
	var lacquer := _material("#584055", 0.34, 0.34)
	var copper := _material("#a87859", 0.65, 0.37)
	var fabric := _material("#394058", 0.0, 0.94)
	var stitch := _material("#918b9d", 0.0, 0.95)
	var violet := _material("#a184bc", 0.08, 0.41, 0.48)
	var aqua := _material("#6ac1c1", 0.1, 0.52, 0.35)
	var carpet := _material("#302b43", 0.0, 0.90)
	_box(Vector3(-5.87,0.009,-0.28),Vector3(2.30,0.018,1.92),carpet)
	for x in [-6.98, -4.76]:
		_box(Vector3(x,0.022,-0.28),Vector3(0.022,0.008,1.85),violet)
	for z in [-1.21, 0.67]:
		_box(Vector3(-5.87,0.022,z),Vector3(2.20,0.008,0.022),violet)
	for i in range(SEAT_X.size()):
		_chair(SEAT_X[i], graphite, lacquer, copper, fabric, stitch)
		var approach := Marker3D.new()
		approach.name = "Approach%d" % i
		approach.position = Vector3(SEAT_X[i],0,0.18)
		add_child(approach)
		approaches.append(approach)
		var seat := Marker3D.new()
		seat.name = "Seat%d" % i
		seat.position = Vector3(SEAT_X[i],0.46,SEAT_Z)
		add_child(seat)
		seats.append(seat)
	_box(TABLE+Vector3(0,0.21,0),Vector3(0.10,0.42,0.13),graphite)
	_box(TABLE+Vector3(0,0.036,0),Vector3(TABLE_PLAN.x,0.072,TABLE_PLAN.y),graphite,0.023)
	_box(TABLE+Vector3(0,0.45,0),Vector3(TABLE_PLAN.x,0.062,TABLE_PLAN.y),copper,0.022)
	_box(TABLE+Vector3(0,0.488,0),Vector3(0.308,0.019,0.347),graphite,0.007)
	for x in [-0.085,0.085]:
		_box(TABLE+Vector3(x,0.503,-0.055),Vector3(0.08,0.008,0.08),aqua)
	_box(Vector3(-6.82,0.56,-1.42),Vector3(0.29,1.12,0.22),graphite,0.035)
	_box(Vector3(-6.82,0.74,-1.297),Vector3(0.17,0.48,0.030),violet,0.015)
	# Mounted backdrop closes the corner and gives the nameplate a real surface.
	_box(Vector3(-6.02,0.87,-1.94),Vector3(1.98,1.74,0.12),graphite,0.032)
	_box(Vector3(-6.02,1.52,-1.868),Vector3(1.73,0.31,0.035),lacquer,0.020)
	_box(Vector3(-6.02,1.38,-1.843),Vector3(1.66,0.016,0.019),violet)
	for index in range(12):
		_box(Vector3(-6.86+index*0.148,0.78,-1.864),Vector3(0.034,1.12,0.032),lacquer)
	for index in range(3):
		_box(Vector3(-6.91,1.57-index*0.097,-1.842),Vector3(0.032,0.048,0.024),aqua)
	var sign_text := Label3D.new()
	sign_text.text = "RAINLINE  /  LOUNGE"
	sign_text.font_size = 56
	sign_text.pixel_size = 0.0027
	sign_text.modulate = Color("#e4ccf2")
	sign_text.outline_size = 5
	sign_text.position = Vector3(-6.02,1.52,-1.832)
	add_child(sign_text)

func aisle_route(seat_index: int) -> PackedVector3Array:
	assert(seat_index >= 0 and seat_index < approaches.size())
	var goal := approaches[seat_index].position
	return PackedVector3Array([PORTAL, AISLE_CORNER, Vector3(goal.x,0,AISLE_CORNER.z), goal])

func _chair(x: float, frame: Material, shell: Material, trim: Material, pad: Material, seam: Material) -> void:
	var origin := Vector3(x,0,SEAT_Z)
	for x_side in [-1.0,1.0]:
		_box(origin+Vector3(x_side*0.285,0.095,0),Vector3(0.072,0.19,0.66),frame,0.018)
		_box(origin+Vector3(x_side*0.335,0.39,0.01),Vector3(0.087,0.45,0.73),shell,0.024)
		_box(origin+Vector3(x_side*0.335,0.63,0.036),Vector3(0.11,0.057,0.62),trim,0.018)
	_box(origin+Vector3(0,0.30,0),Vector3(0.68,0.29,0.72),frame,0.040)
	_box(origin+Vector3(0,0.414,0.033),Vector3(0.59,0.086,0.60),pad,0.033)
	_box(origin+Vector3(0,0.697,-0.301),Vector3(0.72,0.64,0.143),shell,0.042)
	_box(origin+Vector3(0,0.745,-0.211),Vector3(0.59,0.44,0.10),pad,0.038)
	for i in range(4):
		_box(origin+Vector3((i-1.5)*0.13,0.744,-0.155),Vector3(0.004,0.31,0.004),seam)

func _material(tone: String, metal: float, rough: float, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tone)
	mat.metallic = metal
	mat.roughness = rough
	mat.emission_enabled = glow > 0.0
	mat.emission = Color(tone)
	mat.emission_energy_multiplier = glow
	return mat

func _box(at: Vector3, size: Vector3, mat: Material, corner := 0.0) -> void:
	var piece := MeshInstance3D.new()
	if corner > 0.0:
		piece.mesh = Shell.chamfered(size,corner)
	else:
		var box := BoxMesh.new()
		box.size = size
		piece.mesh = box
	piece.position = at
	piece.material_override = mat
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)

func smoke() -> void:
	var solid_plans: Array[Rect2] = []
	for x in SEAT_X:
		solid_plans.append(Rect2(Vector2(x, SEAT_Z) - CHAIR_PLAN * 0.5, CHAIR_PLAN))
	solid_plans.append(Rect2(Vector2(TABLE.x,TABLE.z) - TABLE_PLAN * 0.5,TABLE_PLAN))
	solid_plans.append(Rect2(Vector2(-5.04,-2.83), Vector2(2.47,0.90))) # Mira’s counter
	solid_plans.append(Rect2(Vector2(-6.97,-1.54),Vector2(0.30,0.25))) # lounge marker
	var walked := 0
	for i in range(seats.size()):
		var route := aisle_route(i)
		assert(route[route.size()-1] == approaches[i].position)
		assert(is_equal_approx(seats[i].position.x, approaches[i].position.x))
		for leg in range(route.size()-1):
			for sample in range(33):
				var p := route[leg].lerp(route[leg+1],float(sample)/32)
				assert(p.x < -3.0 and p.x > -8.0 and is_zero_approx(p.y))
				for rect in solid_plans:
					assert(not rect.grow(WALKER_RADIUS).has_point(Vector2(p.x,p.z)))
				walked += 1
	assert(walked == 198)
	print("LOUNGE ZONE SMOKE PASS: two approach markers, 198 clear aisle samples")
