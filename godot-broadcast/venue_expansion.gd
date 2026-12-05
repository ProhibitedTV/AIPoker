extends Node3D
## World-space rooms, shared concourse and future cast approach routes.
## Geometry is static; no teleporting or duplicating AI actors.
const Masterplan = preload("res://venue_masterplan.gd")
const WallGallery = preload("res://wall_gallery.gd")
const Finish = preload("res://surface_finish.gd")
const CasinoFloor = preload("res://casino_floor.gd")
const DicePit = preload("res://dice_pit.gd")
const RouletteSet = preload("res://roulette_set.gd")
const GHOST_TABLE := Vector3(-5.3,0,19.2)
const CONCOURSE := Masterplan.FULL_SPINE
const ROOM_BOUNDS := Masterplan.ACTIVE_ROOMS
const WALKER_RADIUS := 0.30
var masterplan: Node3D
var gallery: Node3D
var gallery_sconces: Array[Vector3] = []
var walls: Array[Rect2] = []
var fixtures: Array[OmniLight3D] = []
var keys: Array[SpotLight3D] = []
var finish_batches: Array[MultiMeshInstance3D] = []
var finish_footprints: Array[Rect2] = []
var acoustic: StandardMaterial3D
var graphite: StandardMaterial3D
var bronze: StandardMaterial3D
var cyan: StandardMaterial3D
var violet: StandardMaterial3D
var amber: StandardMaterial3D

func _mat(hex: String, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = 0.52
	m.emission_enabled = glow > 0
	m.emission = Color(hex)
	m.emission_energy_multiplier = glow
	return m

func _box(at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _wall(rect: Rect2) -> void:
	walls.append(rect)
	var c := rect.get_center()
	_box(Vector3(c.x,1.8,c.y),Vector3(rect.size.x,3.6,rect.size.y),graphite)
	_box(Vector3(c.x,0.12,c.y),Vector3(rect.size.x+0.025,0.18,rect.size.y+0.025),bronze)

func _sign(words: String, at: Vector3, yaw: float, color: Color, size := 0.004) -> void:
	var label := Label3D.new()
	label.text = words
	label.position = at
	label.rotation_degrees.y = yaw
	label.font_size = 64
	label.pixel_size = size
	label.modulate = color
	label.outline_size = 5
	add_child(label)

func _light(at: Vector3, color: Color, power: float, spread: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = power
	lamp.omni_range = spread
	lamp.shadow_enabled = false
	add_child(lamp)
	fixtures.append(lamp)

func _portal(x: float, z: float, words: String, tint: StandardMaterial3D) -> void:
	# A 2.4 m clear doorway, with the frame outside its walking envelope.
	for edge in [-1.27,1.27]:
		_box(Vector3(x,1.37,z+edge),Vector3(0.26,2.74,0.14),bronze)
		_box(Vector3(x,1.37,z+edge),Vector3(0.28,2.58,0.025),tint)
	_box(Vector3(x,2.79,z),Vector3(0.27,0.22,2.68),graphite)
	_sign(words,Vector3(x-signf(x)*0.16,2.78,z),-90.0 if x>0 else 90.0,tint.albedo_color,0.0028)

func _ready() -> void:
	gallery = WallGallery.new()
	gallery.name = "WallGallery"
	add_child(gallery)
	graphite = _mat("#293343",0.29)
	acoustic = _mat("#343348",0.10)
	bronze = Finish.apply(_mat("#b68d66",0.58), "metal")
	cyan = _mat("#63d6eb",0.15,0.88)
	violet = _mat("#c68bea",0.12,0.81)
	amber = _mat("#f0c488",0.25,0.82)
	var carpet := Finish.apply(_mat("#403550"), "cloth")
	var pit_felt := Finish.apply(_mat("#344d49"), "cloth")
	var lounge := Finish.apply(_mat("#43334e"), "cloth")
	var deck := Finish.apply(_mat("#273144"), "rubber")
	_box(Vector3(0,-0.105,15.9),Vector3(18.4,0.21,15.0),deck)
	for key in ROOM_BOUNDS:
		var rect: Rect2 = ROOM_BOUNDS[key]
		var center := rect.get_center()
		var material := pit_felt if key == "pit" else carpet if key == "arcade" else lounge
		_box(Vector3(center.x,0.01,center.y),Vector3(rect.size.x,0.02,rect.size.y),material)
	# Outer perimeter and divided rooms. Corridor stays open at the old foyer.
	_wall(Rect2(-9.2,8.45,7.7,0.18))
	_wall(Rect2(1.5,8.45,7.7,0.18))
	_wall(Rect2(-9.2,8.45,0.18,14.75))
	_wall(Rect2(9.02,8.45,0.18,14.75))
	# Keep the existing wall wings; the central opening continues into the masterplan.
	_wall(Rect2(-9.2,23.0,7.85,0.20))
	_wall(Rect2(1.35,23.0,7.85,0.20))
	masterplan = Masterplan.new()
	masterplan.name = "VenueMasterplan"
	add_child(masterplan)
	_wall(Rect2(-9.1,15.4,7.6,0.20))
	# Pit doorway at z=13.2; arcade at 12.5; Ghost at 19.0.
	for span in [Vector2(8.6,12.0),Vector2(14.4,23.0)]:
		_wall(Rect2(1.42,span.x,0.18,span.y-span.x))
	for span in [Vector2(8.6,11.3),Vector2(13.7,17.8),Vector2(20.2,23.0)]:
		_wall(Rect2(-1.6,span.x,0.18,span.y-span.x))
	_portal(1.51,13.2,"THE PIT",amber)
	_portal(-1.51,12.5,"ORBIT ARCADE",cyan)
	_portal(-1.51,19.0,"GHOST LOUNGE",violet)
	# Recessed-looking carpet borders and overhead light strips.
	for z in range(9,23):
		for x in [-1.05,1.05]:
			_box(Vector3(x,0.035,float(z)+0.22),Vector3(0.04,0.018,0.55),cyan)
	for z in [10.2,14.2,18.2,21.6]:
		_box(Vector3(0,3.35,z),Vector3(2.50,0.12,0.19),graphite)
		_box(Vector3(0,3.27,z),Vector3(2.10,0.025,0.08),cyan)
	_box(Vector3(0,3.38,23.10),Vector3(2.70,0.44,0.23),graphite)
	_sign("TABLE GAMES",Vector3(5.3,2.76,8.66),0,Color("#ffdc9a"))
	_sign("ORBIT / ARCADE",Vector3(-5.5,2.76,8.66),0,Color("#a2efff"))
	_sign("GHOST / STRATEGY LOUNGE",Vector3(-5.3,2.76,15.63),0,Color("#ecd2ff"))
	for z in [11.0,14.7,18.0,21.0]:
		_box(Vector3(5.45,3.35,z),Vector3(4.6,0.15,0.22),bronze)
		_box(Vector3(5.45,3.25,z),Vector3(4.2,0.035,0.07),amber)
	for z in [10.4,14.2]:
		_box(Vector3(-5.3,3.35,z),Vector3(4.9,0.13,0.25),graphite)
		_box(Vector3(-5.3,3.25,z),Vector3(4.5,0.035,0.09),cyan)
	_box(Vector3(-5.3,3.35,19.2),Vector3(4.7,0.15,0.22),bronze)
	_box(Vector3(-5.3,3.25,19.2),Vector3(4.3,0.035,0.09),violet)
	# Wall sconces and fins give each light pool a visible source. No extra Light3D
	# nodes, transparent overlays or per-frame pulses are needed for these fixtures.
	for z in [11.2, 14.8, 18.2, 21.4]:
		_sconce(Vector3(8.87, 1.73, z), amber)
	for z in [10.3, 13.45]:
		_sconce(Vector3(-8.91, 1.77, z), cyan)
	for z in [16.82, 19.17, 21.50]:
		_sconce(Vector3(-8.91, 1.75, z), violet)
	# Lounge furniture dedicated to bluffing and future tabletop strategy.
	_box(GHOST_TABLE+Vector3(0,0.23,0),Vector3(0.18,0.46,0.18),bronze)
	_box(GHOST_TABLE+Vector3(0,0.47,0),Vector3(1.10,0.05,0.78),graphite)
	for x in [-0.85,0.85]:
		_box(GHOST_TABLE+Vector3(x,0.25,0),Vector3(0.58,0.50,0.60),graphite)
		_box(GHOST_TABLE+Vector3(x,0.53,0),Vector3(0.53,0.10,0.55),lounge)
		_box(GHOST_TABLE+Vector3(x+signf(x)*0.27,0.77,0),Vector3(0.09,0.40,0.58),lounge)
	_light(Vector3(-6.53,2.22,19.14),Color("#c596f1"),1.86,3.7)
	_light(Vector3(-7.19,2.12,11.08),Color("#6ce2ff"),1.58,3.5)
	_light(Vector3(-4.10,2.37,11.76),Color("#ed82bf"),1.48,3.5)
	_light(Vector3(7.0,2.7,18.0),Color("#ffe1b8"),1.45,3.2)
	_light(Vector3(5.0,2.7,21.0),Color("#c7f2dd"),1.45,3.2)
	_light(Vector3(0,2.9,13.1),Color("#a9d8ef"),0.8,3.8)
	_light(Vector3(0,2.9,19.0),Color("#dcc4f6"),0.8,3.8)
	_light(Vector3(0,2.86,9.72),Color("#a9d8ef"),1.05,3.65)
	for table in [CasinoFloor.BLACKJACK, CasinoFloor.BACCARAT, RouletteSet.LOCATION, DicePit.LOCATION]:
		_table_key(table, "#fff0df", 0.89)
	_table_key(GHOST_TABLE, "#edf4ff", 0.55)
	_finish_rooms(lounge)

# Static, instanced architectural finish. Each material uses one mesh batch;
# no extra light sources, animated shaders, transparent geometry or shadow passes.
func _detail(parts: Array[Transform3D], at: Vector3, size: Vector3) -> void:
	parts.append(Transform3D(Basis.from_scale(size),at))

func _batch(parts: Array[Transform3D], mat: Material, title: String) -> void:
	assert(not parts.is_empty())
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = unit
	mm.instance_count = parts.size()
	for i in range(parts.size()):
		mm.set_instance_transform(i,parts[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = title
	batch.multimesh = mm
	batch.material_override = mat
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	finish_batches.append(batch)

func _finish_rooms(upholstery: Material) -> void:
	var panel := Finish.apply(_mat("#45505e",0.22),"metal")
	var dark := _mat("#202b3a",0.26)
	var ceiling := _mat("#303745",0.14)
	var warm := _mat("#bb9a79",0.30,0.22)
	var strips: Array[Transform3D] = []
	var panels: Array[Transform3D] = []
	var recesses: Array[Transform3D] = []
	var overhead: Array[Transform3D] = []
	var markers: Array[Transform3D] = []
	var bronze_parts: Array[Transform3D] = []
	var cyan_parts: Array[Transform3D] = []
	var violet_parts: Array[Transform3D] = []
	# Wall cladding stays within 6 cm of the existing outer surfaces.
	# Broad lower panels, horizontal reveals and upper vertical ribs give
	# the walls a deliberate module rather than an uninterrupted flat plane.
	for side in [-1.0,1.0]:
		for i in range(12):
			var z := 9.18+float(i)*1.15
			# The current gallery and sconces are accepted fixtures. Keep their modules clear.
			var reserved := false
			for mount in gallery.prints:
				var at: Vector3 = mount[2]
				if absf(at.x) > 8.0 and signf(at.x) == side and absf(at.z-z) < float(mount[4])*0.25+0.69:
					reserved = true
			for at in gallery_sconces:
				if signf(at.x) == side and absf(at.z-z) < 0.97:
					reserved = true
			if reserved:
				continue
			var x: float = side*8.985
			_detail(panels,Vector3(x,0.65,z),Vector3(0.045,0.88,1.04))
			_detail(recesses,Vector3(x,2.65,z),Vector3(0.045,0.76,1.03))
			_detail(bronze_parts,Vector3(x-side*0.018,1.15,z),Vector3(0.028,0.025,1.04))
			_detail(strips,Vector3(x-side*0.022,2.65,z-0.47),Vector3(0.035,0.76,0.04))
	# Concourse wall panels stop well short of all three portals.
	for side in [-1.0,1.0]:
		var spans := [Vector2(8.72,11.84),Vector2(14.56,22.84)] if side>0 else [Vector2(8.72,11.14),Vector2(13.86,17.64),Vector2(20.36,22.84)]
		for span: Vector2 in spans:
			var count := maxi(1,floori((span.y-span.x)/0.92))
			var pitch := (span.y-span.x)/float(count)
			for i in range(count):
				var z := span.x+(float(i)+0.5)*pitch
				var x: float = side*1.387
				_detail(panels,Vector3(x,0.72,z),Vector3(0.05,1.05,pitch-0.08))
				_detail(recesses,Vector3(x,2.22,z),Vector3(0.045,1.45,pitch-0.08))
				_detail(strips,Vector3(x-side*0.026,1.32,z),Vector3(0.028,0.045,pitch-0.08))
	# Continuous ceiling above existing sconces and keys, with recessed
	# acoustic tiles. Cameras are below the new soffit.
	for key in ROOM_BOUNDS:
		var rect: Rect2 = ROOM_BOUNDS[key]
		var c := rect.get_center()
		_detail(overhead,Vector3(c.x,3.69,c.y),Vector3(rect.size.x,0.16,rect.size.y))
		var count := floori(rect.size.y/1.1)
		for i in range(count):
			var z := rect.position.y+(float(i)+0.5)*rect.size.y/float(count)
			_detail(recesses,Vector3(c.x,3.58,z),Vector3(rect.size.x-0.46,0.055,0.045))
	_detail(overhead,Vector3(0,3.69,15.7),Vector3(2.82,0.16,14.35))
	for z in [9.25,11.45,13.65,15.85,18.05,20.25,22.45]:
		for x in [-1.17,1.17]:
			_detail(cyan_parts,Vector3(x,3.57,z),Vector3(0.036,0.035,1.22))
	# Floor inlays identify each zone without raised trip edges.
	for x in [3.10,8.45]:
		_detail(bronze_parts,Vector3(x,0.032,15.8),Vector3(0.028,0.008,12.9))
	for z in [9.1,14.9]:
		_detail(cyan_parts,Vector3(-5.35,0.032,z),Vector3(6.5,0.008,0.028))
	for z in [17.15,21.4]:
		_detail(violet_parts,Vector3(-5.3,0.032,z),Vector3(4.6,0.008,0.028))
	for x in [-1.0,0.0,1.0]:
		_detail(markers,Vector3(x,0.025,8.95),Vector3(0.29,0.008,0.055))
	# Ghost Lounge: a fitted banquette and wall console, positioned outside
	# the actual game approach. Record the complete furniture footprint.
	var bench := Vector3(-8.35,0,19.0)
	finish_footprints.append(Rect2(-8.77,17.45,0.84,3.10))
	_detail(recesses,bench+Vector3(0,0.23,0),Vector3(0.84,0.46,3.10))
	_detail(bronze_parts,bench+Vector3(0.37,0.14,0),Vector3(0.045,0.055,3.02))
	for i in range(4):
		var z := (float(i)-1.5)*0.74
		_box(bench+Vector3(0.06,0.49,z),Vector3(0.69,0.12,0.70),upholstery)
		_box(bench+Vector3(-0.28,0.87,z),Vector3(0.16,0.63,0.70),upholstery)
	var console := Vector3(-6.45,0,22.51)
	finish_footprints.append(Rect2(-8.05,22.20,3.20,0.62))
	_detail(recesses,console+Vector3(0,0.53,0),Vector3(3.20,1.06,0.62))
	_detail(bronze_parts,console+Vector3(0,1.08,0),Vector3(3.20,0.05,0.65))
	for x in [-1.06,0.0,1.06]:
		_detail(panels,console+Vector3(x,0.60,-0.32),Vector3(0.96,0.66,0.025))
		_detail(violet_parts,console+Vector3(x,0.82,-0.345),Vector3(0.17,0.025,0.02))
	_sign("GHOST / PRIVATE SALON",Vector3(-6.45,1.72,22.86),180,Color("#e4caff"),0.0030)
	_batch(panels,panel,"Cladding")
	_batch(recesses,dark,"Reveals")
	_batch(strips,graphite,"PanelRibs")
	_batch(overhead,ceiling,"Ceilings")
	_batch(markers,warm,"ThresholdInlays")
	_batch(bronze_parts,bronze,"BronzeInlays")
	_batch(cyan_parts,cyan,"ArcadeInlays")
	_batch(violet_parts,violet,"LoungeInlays")

func _sconce(at: Vector3, accent: Material) -> void:
	gallery_sconces.append(at)
	var inset := -signf(at.x)
	_box(at, Vector3(0.08,1.32,0.84), acoustic)
	_box(at + Vector3(inset*0.058,-0.29,0), Vector3(0.023,0.036,0.66), bronze)
	for z in [-0.23, 0.23]:
		var fin := _box(at + Vector3(inset*0.060,0.05,z), Vector3(0.028,0.47,0.035), accent)
		fin.rotation.x = 0.26 * signf(z)

func _table_key(at: Vector3, tint: String, height: float) -> void:
	var lamp := SpotLight3D.new()
	lamp.position = at + Vector3(-0.50, 2.73, 1.04)
	lamp.light_color = Color(tint)
	lamp.light_energy = 2.15
	lamp.spot_range = 3.70
	lamp.spot_angle = 37.0
	lamp.spot_angle_attenuation = 1.40
	lamp.shadow_enabled = false
	add_child(lamp)
	lamp.look_at(to_global(at + Vector3(0,height,0)))
	keys.append(lamp)

func route(room: String) -> PackedVector3Array:
	# Shared centerline ending in each room's clear threshold, not a seat.
	var z: float = {"pit":13.2,"arcade":12.5,"ghost":19.0}[room]
	var x := 2.1 if room == "pit" else -2.1
	return PackedVector3Array([Vector3(0,0,7.2),Vector3(0,0,z),Vector3(x,0,z)])

func smoke() -> void:
	assert(ROOM_BOUNDS.size() == 3 and fixtures.size() == 8 and keys.size() == 5)
	assert(finish_batches.size() == 8 and finish_footprints.size() == 2)
	var instances := 0
	for batch in finish_batches:
		assert(batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		instances += batch.multimesh.instance_count
	assert(instances > 100 and instances < 300)
	print("VENUE FINISH: %d static detail instances / 8 batches / no added lights" % instances)
	for key in ROOM_BOUNDS:
		var points := route(key)
		var bounds: Rect2 = ROOM_BOUNDS[key]
		assert(bounds.has_point(Vector2(points[-1].x,points[-1].z)))
		for i in range(points.size()-1):
			var a: Vector3 = points[i]
			var b: Vector3 = points[i+1]
			for j in range(81):
				var p := a.lerp(b,float(j)/80.0)
				for wall in walls:
					assert(not wall.grow(WALKER_RADIUS).has_point(Vector2(p.x,p.z)))
	for lamp in fixtures:
		assert(not lamp.shadow_enabled and lamp.omni_range <= 3.8)
	for lamp in keys:
		assert(not lamp.shadow_enabled and lamp.spot_range <= 3.8)
	print("VENUE SMOKE PASS: three enclosed rooms, clear concourse and thresholds, bounded local lights")

# Explicit display destinations; no actor movement yet.
const GAME_ROOMS := {"blackjack":"pit","baccarat":"pit","roulette":"pit",
	"craps":"pit","sic_bo":"pit","slots":"arcade","liars_dice":"ghost"}
const GAME_APPROACHES := {
	"blackjack":Vector3(4.85,0,13.2),
	"baccarat":Vector3(5.85,0,16.75),
	"roulette":Vector3(7.0,0,19.25),
	"craps":Vector3(5.0,0,22.15),
	"sic_bo":Vector3(5.0,0,22.15),
	"slots":Vector3(-7.7,0,12.5),
	"liars_dice":Vector3(-5.3,0,20.2)}

func game_route(game: String) -> PackedVector3Array:
	var points := route(GAME_ROOMS[game])
	var goal: Vector3 = GAME_APPROACHES[game]
	var last: Vector3 = points[points.size()-1]
	if not is_equal_approx(last.z,goal.z):
		points.append(Vector3(last.x,0,goal.z))
	points.append(goal)
	return points

func verify_game_routes(table_solids: Array[Rect2]) -> void:
	var obstacles: Array[Rect2] = []
	obstacles.append_array(walls)
	obstacles.append_array(table_solids)
	obstacles.append_array(finish_footprints)
	# Physical footprint of the wheel, dice pit, and new lounge furniture.
	obstacles.append(Rect2(6.20,17.20,1.60,1.60))
	obstacles.append(Rect2(3.925,20.325,2.15,1.15))
	obstacles.append(Rect2(-5.85,18.81,1.10,0.78))
	for x in [-6.15,-4.45]:
		obstacles.append(Rect2(x-0.29,18.90,0.58,0.60))
	for game in GAME_ROOMS:
		var points := game_route(game)
		var bounds: Rect2 = ROOM_BOUNDS[GAME_ROOMS[game]]
		var goal: Vector3 = points[points.size()-1]
		assert(bounds.grow(-WALKER_RADIUS).has_point(Vector2(goal.x,goal.z)))
		for i in range(points.size()-1):
			var a: Vector3 = points[i]
			var b: Vector3 = points[i+1]
			for j in range(81):
				var p := a.lerp(b,float(j)/80.0)
				for obstacle in obstacles:
					assert(not obstacle.grow(WALKER_RADIUS).has_point(Vector2(p.x,p.z)),
						"Blocked approach to %s at %s" % [game,p])
	print("VENUE APPROACH SMOKE PASS: all seven game routes clear of modeled footprints")
