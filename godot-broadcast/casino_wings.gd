extends Node3D
## Real adjacent interiors in one world, not alternate versions of the same table.
const Finish = preload("res://surface_finish.gd")
const KEYS := ["roulette", "craps", "sic_bo"]
const TITLES := ["THE GILDED WHEEL", "VOLTAGE DICE HALL", "VERMILION CHAMBER"]
const GAMES := ["EUROPEAN ROULETTE", "CRAPS", "SIC BO"]
const CENTERS := [-4.3, 2.4, 9.1]
const TINTS := ["#efbc74", "#56d8da", "#ff817e"]
const WALLS := ["#544451", "#344b58", "#603550"]
const FLOORS := ["#4e4050", "#334a56", "#573c54"]
const TABLE_X := 16.9
const HALL_X := 11.0
const ENTRY_Z := 2.4
const PORTAL_HALF := 1.04
const WALL_HEIGHT := 3.0
var obstacles: Array[Rect2] = []
var lights: Array[OmniLight3D] = []
var keys: Array[SpotLight3D] = []

static func table_at(key: String) -> Vector3:
	return Vector3(TABLE_X, 0, CENTERS[KEYS.find(key)])

static func overview_at(key: String) -> Vector3:
	return table_at(key) + Vector3(-2.75, 2.35, 2.42)

static func overview_target(key: String) -> Vector3:
	return table_at(key) + Vector3(0.60, 1.42, -0.50)

func _ready() -> void:
	var shell := _material("#222938", 0.32)
	var trim := Finish.apply(_material("#c4996a", 0.55), "metal")
	var hall := _material("#312e42", 0.10)
	_box(Vector3(HALL_X, -0.10, ENTRY_Z), Vector3(3.7, 0.19, 20.1), hall)
	_box(Vector3(HALL_X, 3.06, ENTRY_Z), Vector3(3.7, 0.17, 20.1), shell)
	_box(Vector3(HALL_X, 0.008, ENTRY_Z), Vector3(1.55, 0.014, 19.7), Finish.apply(_material("#535063"), "cloth"))
	for x in [10.19, 11.81]:
		_box(Vector3(x, 0.022, ENTRY_Z), Vector3(0.036, 0.013, 19.7), trim)
	for z in [-7.65, 12.45]:
		_wall(Vector3(HALL_X, 1.5, z), Vector3(3.73, WALL_HEIGHT, 0.18), shell)
	# The former casino exterior is open here; extend its wall only outside the old footprint.
	_wall(Vector3(9.25, 1.5, -5.72), Vector3(0.22, WALL_HEIGHT, 3.9), shell)
	_wall(Vector3(9.25, 1.5, 8.89), Vector3(0.22, WALL_HEIGHT, 7.12), shell)
	var entry_glow := _material("#7fe4db", 0.16, 0.70)
	for z in [-6.45, -4.47, -2.49, -0.51, 1.47, 3.45, 5.43, 7.41, 9.39, 11.37]:
		_box(Vector3(HALL_X,2.95,z), Vector3(2.08,0.13,0.22), shell)
		_box(Vector3(HALL_X,2.874,z), Vector3(1.65,0.020,0.072), entry_glow)
	for i in range(KEYS.size()):
		var z: float = CENTERS[i]
		var lamp_trim := _material(TINTS[i], 0.12, 0.58)
		_box(Vector3(9.40,1.31,z), Vector3(0.07,1.77,1.20), hall)
		_box(Vector3(9.452,1.45,z), Vector3(0.023,1.48,0.044), lamp_trim)
		_sign("%02d" % (i+5), Vector3(9.46,1.67,z-0.32), 0.0022, TINTS[i], 90.0)
	_portal(9.25, ENTRY_Z, 1.11, shell, entry_glow)
	_sign("RAINLINE EAST  /  05–07", Vector3(9.04, 2.68, ENTRY_Z), 0.0021, "#a5ebe0", -90.0)
	for i in range(KEYS.size()):
		_room(i, shell, trim)
	for z in CENTERS:
		_light(Vector3(HALL_X, 2.68, z), "#b8cdff", 1.28, 3.65)

func _room(i: int, shell: Material, trim: Material) -> void:
	var z: float = CENTERS[i]
	var panel := _material(WALLS[i], 0.28)
	var floor_mat := Finish.apply(_material(FLOORS[i], 0.11), "rubber")
	var neon := _material(TINTS[i], 0.12, 0.74)
	_box(Vector3(16.55, -0.10, z), Vector3(7.4, 0.19, 6.70), floor_mat)
	_box(Vector3(16.55, 3.06, z), Vector3(7.4, 0.17, 6.70), panel)
	_wall(Vector3(20.25, 1.5, z), Vector3(0.20, WALL_HEIGHT, 6.70), panel)
	_wall(Vector3(16.55, 1.5, z-3.35), Vector3(7.55, WALL_HEIGHT, 0.17), panel)
	if i == 2:
		_wall(Vector3(16.55, 1.5, z+3.35), Vector3(7.55, WALL_HEIGHT, 0.17), panel)
	var flank := 3.35 - PORTAL_HALF
	for side in [-1.0, 1.0]:
		_wall(Vector3(12.85, 1.5, z + side*(PORTAL_HALF + flank*0.5)), Vector3(0.24, WALL_HEIGHT, flank), panel)
		_box(Vector3(13.52, 0.018, z+side*0.82), Vector3(1.28, 0.014, 0.035), neon)
	_portal(12.85, z, PORTAL_HALF, trim, neon)
	_sign("%02d  /  %s" % [5+i, GAMES[i]], Vector3(12.66, 2.64, z), 0.00185, TINTS[i], -90.0)
	_sign(TITLES[i], Vector3(20.08, 1.92, z), 0.0030, TINTS[i], -90.0)
	_sign(GAMES[i], Vector3(20.07, 1.58, z), 0.00165, "#ffe5ca", -90.0)
	_box(Vector3(20.12, 1.75, z), Vector3(0.055, 0.025, 4.58), neon)
	_box(Vector3(16.98, 0.012, z), Vector3(4.75, 0.016, 4.58), Finish.apply(_material("#46505f"), "cloth"))
	for side in [-1.0, 1.0]:
		_box(Vector3(17.0, 0.026, z+side*2.14), Vector3(4.58, 0.011, 0.028), trim)
		for n in range(4):
			var stripe: float = (n-1.5) * 1.28
			_box(Vector3(16.80+stripe, 2.73, z+side*1.93), Vector3(0.88, 0.058, 0.090), neon)
			_box(Vector3(16.80+stripe, 2.86, z+side*1.93), Vector3(1.01, 0.21, 0.19), shell)
	# Banquette, drink shelf, and side seats live outside the approach to the table.
	var upholstery := Finish.apply(_material(["#965e69", "#497486", "#a75369"][i], 0.03), "cloth")
	for n in range(3):
		var seat_x := 17.63 + n*0.66
		_box(Vector3(seat_x, 0.22, z-2.67), Vector3(0.64, 0.39, 0.66), shell)
		_box(Vector3(seat_x, 0.454, z-2.64), Vector3(0.59, 0.11, 0.60), upholstery)
		_box(Vector3(seat_x, 0.74, z-2.94), Vector3(0.60, 0.63, 0.15), upholstery)
	_box(Vector3(18.29,0.14,z-2.33),Vector3(1.96,0.043,0.021),trim)
	for side in [-1.0, 1.0]:
		var seat_z: float = z + side*1.23
		_box(Vector3(18.20,0.025,seat_z),Vector3(0.38,0.046,0.42),shell)
		_box(Vector3(18.20,0.29,seat_z),Vector3(0.12,0.53,0.13),trim)
		_box(Vector3(18.20,0.56,seat_z),Vector3(0.43,0.11,0.43),upholstery)
		_box(Vector3(18.39,0.77,seat_z),Vector3(0.08,0.38,0.37),upholstery)
	_box(Vector3(20.02,1.05,z), Vector3(0.38,0.09,2.18), trim)
	for n in range(3):
		_box(Vector3(19.91,1.14,z+(n-1.0)*0.62), Vector3(0.12,0.12,0.13), neon)
	# Each room's backdrop has its own silhouette, not just a hue swap.
	if i == 0:
		for n in range(9):
			var a := TAU * float(n) / 9.0
			_box(Vector3(19.98, 2.25+sin(a)*0.36, z+cos(a)*2.55), Vector3(0.095, 0.065, 0.24), trim)
	elif i == 1:
		for n in range(6):
			var rib := _box(Vector3(20.01, 1.23, z+(n-2.5)*0.88), Vector3(0.12, 1.06, 0.10), neon)
			rib.rotation.x = 0.38
	else:
		for n in range(5):
			_box(Vector3(20.01, 2.28, z+(n-2.0)*1.08), Vector3(0.10, 0.27, 0.28), trim)
			_box(Vector3(19.94, 2.26, z+(n-2.0)*1.08), Vector3(0.05, 0.14, 0.17), neon)
	# Colored room wash is separate from the neutral key that reads the dice and wheel.
	_light(Vector3(18.95, 2.05, z+0.52), TINTS[i], 1.32, 3.30)
	_table_key(table_at(KEYS[i]), ["#fff1db", "#e8f6ff", "#fff0df"][i])

func _portal(x: float, z: float, half_width: float, frame: Material, accent: Material) -> void:
	for side in [-1.0, 1.0]:
		_wall(Vector3(x, 1.24, z+side*(half_width+0.085)), Vector3(0.44, 2.48, 0.17), frame)
		_box(Vector3(x-0.236, 1.15, z+side*(half_width+0.085)), Vector3(0.024, 2.15, 0.045), accent)
	_box(Vector3(x, 2.67, z), Vector3(0.43, 0.48, half_width*2.0+0.34), frame)
	_box(Vector3(x-0.23, 2.46, z), Vector3(0.025, 0.030, half_width*2.0), accent)

func _material(hex: String, metal := 0.0, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = 0.60
	m.emission_enabled = energy > 0.0
	m.emission = Color(hex)
	m.emission_energy_multiplier = energy
	return m

func _box(at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _wall(at: Vector3, size: Vector3, mat: Material) -> void:
	_box(at, size, mat)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.position = at
	body.add_child(collision)
	add_child(body)
	obstacles.append(Rect2(Vector2(at.x-size.x*0.5, at.z-size.z*0.5), Vector2(size.x,size.z)))

func _sign(copy: String, at: Vector3, size: float, color: String, yaw: float) -> void:
	var label := Label3D.new()
	label.text = copy
	label.position = at
	label.rotation_degrees.y = yaw
	label.font_size = 56
	label.pixel_size = size
	label.modulate = Color(color)
	label.outline_size = 3
	add_child(label)

func _light(at: Vector3, color: String, strength: float, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(color)
	lamp.light_energy = strength
	lamp.omni_range = radius
	lamp.shadow_enabled = false
	add_child(lamp)
	lights.append(lamp)

func _table_key(at: Vector3, tint: String) -> void:
	var lamp := SpotLight3D.new()
	lamp.position = at + Vector3(-0.50, 2.73, 1.04)
	lamp.light_color = Color(tint)
	lamp.light_energy = 2.15
	lamp.spot_range = 3.70
	lamp.spot_angle = 37.0
	lamp.spot_angle_attenuation = 1.40
	lamp.shadow_enabled = false
	add_child(lamp)
	lamp.look_at(to_global(at + Vector3(0,0.90,0)))
	keys.append(lamp)

func smoke() -> void:
	assert(lights.size() == 6 and keys.size() == 3)
	for lamp in lights:
		assert(not lamp.shadow_enabled and lamp.omni_range <= 3.7)
	for lamp in keys:
		assert(not lamp.shadow_enabled and lamp.spot_range <= 3.8)
	for key in KEYS:
		var z := table_at(key).z
		# 0.90 m wide clear route: original floor → connected corridor → each stage.
		for path in [Rect2(8.70, ENTRY_Z-0.45, HALL_X-8.70, 0.90),
				Rect2(HALL_X-0.45, minf(z,ENTRY_Z), 0.90, absf(z-ENTRY_Z)+0.02),
				Rect2(HALL_X, z-0.45, TABLE_X-1.35-HALL_X, 0.90)]:
			for obstacle in obstacles:
				assert(not obstacle.intersects(path))
	print("CASINO WINGS SMOKE PASS: 3 connected rooms, 0.90 m clear routes, 6 bounded washes and 3 table keys")
