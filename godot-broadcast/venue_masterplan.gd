extends Node3D
## Canonical room IDs and buildout coordinates. Existing gameplay stays in place.
## Reserved rooms are real shells and walkable approaches, not playable games.
const Machined = preload("res://machined_shell.gd")
const ACTIVE_ROOMS := {
	"pit": Rect2(1.6,8.6,7.5,14.4),
	"arcade": Rect2(-9.1,8.6,7.5,6.8),
	"ghost": Rect2(-9.1,15.6,7.5,7.4),
}
const GRAND_SPINE := Rect2(-1.50,23.0,3.0,17.80)
const FULL_SPINE := Rect2(-1.35,8.4,2.70,32.40)
const NEW_ROOMS := {
	"salon": Rect2(1.70,23.18,9.22,8.50),
	"switchyard": Rect2(-10.92,23.18,9.22,8.50),
	"vault": Rect2(1.70,31.90,9.22,8.78),
	"house": Rect2(-10.92,31.90,9.22,8.78),
	"court": Rect2(-10.92,40.90,21.84,4.18),
}
const LABELS := {
	"salon":"HIGH CARD SALON",
	"switchyard":"THE SWITCHYARD",
	"vault":"BLACK VAULT",
	"house":"HOUSE OPERATIONS",
	"court":"SKYLINE COURT",
}
# Two usable staging pads per wing. Use these IDs in future game/asset work.
const PADS := {
	"salon":[Vector3(5.4,0,27.0),Vector3(8.2,0,29.15)],
	"switchyard":[Vector3(-5.4,0,27.0),Vector3(-8.2,0,29.15)],
	"vault":[Vector3(5.4,0,35.96),Vector3(8.2,0,38.1)],
	"house":[Vector3(-5.4,0,35.96),Vector3(-8.2,0,38.1)],
	"court":[Vector3(-4.25,0,43.08),Vector3(4.25,0,43.08)],
}
const PORTALS := {"salon":Vector2(1.6,27.5),"switchyard":Vector2(-1.6,27.5),
	"vault":Vector2(1.6,36.3),"house":Vector2(-1.6,36.3),"court":Vector2(0,40.8)}
const PORTAL_HALF_WIDTH := 1.30
const ROUTE_RADIUS := 0.42
var footprint_walls: Array[Rect2] = []
var furnishings: Array[Rect2] = []
var lamps: Array[OmniLight3D] = []
var shell: StandardMaterial3D
var brass: StandardMaterial3D
var route_ink: StandardMaterial3D
var chairs: StandardMaterial3D

func _ready() -> void:
	var finish = preload("res://surface_finish.gd")
	shell = finish.apply(_material("#374150",0.19,0.62),"metal")
	brass = finish.apply(_material("#b08b66",0.57,0.45),"metal")
	chairs = finish.apply(_material("#51405c",0.03,0.86),"cloth")
	route_ink = _material("#76c7cf",0.12,0.44,0.54)
	var subfloor := _material("#222b37",0.03,0.88)
	var runner := finish.apply(_material("#424754",0.07,0.80),"cloth")
	_box(Vector3(0,-0.106,34.06),Vector3(22.18,0.21,22.32),subfloor)
	_box(Vector3(0,0.008,31.9),Vector3(2.87,0.014,17.82),runner)
	_box(Vector3(0,3.72,31.9),Vector3(3.33,0.20,17.82),shell)
	for x in [-1.27,1.27]:
		_box(Vector3(x,0.024,31.9),Vector3(0.025,0.011,17.68),brass)
	for z in [24.2,26.7,29.2,31.7,34.2,36.7,39.2]:
		_box(Vector3(0,3.59,z),Vector3(2.95,0.12,0.32),shell)
		_box(Vector3(0,3.516,z),Vector3(1.97,0.027,0.081),route_ink)
	_enclosure()
	# Reception feel is supplied by actual signed doors, a covered central
	# corridor and room-specific finishes, not by turning whole walls neon.
	for key in NEW_ROOMS:
		_make_room(key)
	_label("RAINLINE  /  GRAND CONCOURSE",Vector3(0,2.93,23.20),180.0,"#d1e5e6",0.0028)
	_label("SKYLINE COURT",Vector3(0,2.85,40.94),180.0,"#c4ecf5",0.0034)
	_light(Vector3(0,3.05,25.15),"#c4dfff",0.92,3.6)
	_light(Vector3(0,3.05,34.90),"#ecd7fa",0.99,3.6)

func _enclosure() -> void:
	for sign_x in [-1.0,1.0]:
		_wall(Rect2(-11.07 if sign_x < 0.0 else 10.92,23.0,0.15,22.19))
		_wall(Rect2(-11.07 if sign_x < 0.0 else 9.20,23.0,1.87,0.17))
		_wall(Rect2(-10.92 if sign_x < 0.0 else 1.70,31.73,9.22,0.17))
		_wall(Rect2(-10.92 if sign_x < 0.0 else 1.70,40.71,9.22,0.19))
		var x: float = sign_x*1.60-0.09
		var a := 23.0
		for doorway in [27.5,36.3]:
			var end: float = doorway-PORTAL_HALF_WIDTH
			_wall(Rect2(x,a,0.18,end-a))
			a = doorway+PORTAL_HALF_WIDTH
		_wall(Rect2(x,a,0.18,40.90-a))
	_wall(Rect2(-11.07,45.08,22.14,0.18))

func _make_room(key: String) -> void:
	var rect: Rect2 = NEW_ROOMS[key]
	var center := rect.get_center()
	var palette := {"salon":"#e8b47c","switchyard":"#70c9c1","vault":"#de9c9e","house":"#a4b5d9","court":"#91dbe5"}
	var floor_tones := {"salon":"#3a3442","switchyard":"#2e4149","vault":"#432e41","house":"#34394a","court":"#2b3747"}
	var tint: String = palette[key]
	var carpet := preload("res://surface_finish.gd").apply(_material(floor_tones[key],0.06,0.84),"cloth")
	var satin := _material("#665b68",0.35,0.52) if key == "vault" else _material("#4f616e",0.38,0.50)
	var pale := _material(tint,0.24,0.45,0.48)
	_box(Vector3(center.x,0.014,center.y),Vector3(rect.size.x,0.022,rect.size.y),carpet)
	_box(Vector3(center.x,3.72,center.y),Vector3(rect.size.x,0.20,rect.size.y),shell)
	for depth in [-0.27,0.27]:
		_box(Vector3(center.x,3.585,center.y+depth*rect.size.y),Vector3(rect.size.x*0.77,0.12,0.24),shell)
		_box(Vector3(center.x,3.513,center.y+depth*rect.size.y),Vector3(rect.size.x*0.64,0.025,0.061),pale)
	for bay: Vector3 in PADS[key]:
		for side in [-1.0,1.0]:
			_box(bay+Vector3(side*0.97,0.033,0),Vector3(0.021,0.012,1.86),brass)
			_box(bay+Vector3(0,0.033,side*0.93),Vector3(1.95,0.012,0.018),brass)
	if key == "court":
		_bench(Vector3(-7.8,0,44.19),true)
		_bench(Vector3(7.8,0,44.19),true)
		_label("SKYLINE COURT   /   RAINLINE",Vector3(0,2.26,45.06),180.0,tint,0.0043)
		_court_feature(pale)
	else:
		var door: Vector2 = PORTALS[key]
		_gate(door,LABELS[key],pale,tint)
		var side := signf(center.x)
		var inside_x := side*10.89
		_label(LABELS[key],Vector3(inside_x,2.34,center.y),-side*90.0,tint,0.0037)
		_box(Vector3(inside_x-side*0.025,2.08,center.y),Vector3(0.038,0.022,4.20),pale)
		_bench(Vector3(side*10.20,0,center.y-2.56),false)
		_identity(key, side, center.y, pale, satin)
		_light(Vector3(center.x+side*1.77,2.42,center.y+0.78),tint,1.65,3.60)

func _identity(key: String, side: float, z: float, accent: Material, satin: Material) -> void:
	# Sculpted and visually distinct room features use wall space only, except
	# the operations console, whose approach keep-out is registered below.
	var x := side*10.85
	match key:
		"salon":
			_plate(Vector3(x,1.33,z+1.84),Vector3(0.07,1.72,2.73),0.023,satin)
			for i in range(11):
				var off := (float(i)-5.0)*0.22
				var h := 1.28-absf(off)*0.46
				_plate(Vector3(x-side*0.061,1.23,z+1.84+off),Vector3(0.046,h,0.089),0.014,brass)
			_plate(Vector3(x-side*0.068,1.81,z+1.84),Vector3(0.058,0.037,2.19),0.013,accent)
		"switchyard":
			for i in range(3):
				var off := (float(i)-1.0)*1.08
				_plate(Vector3(x,1.26,z+1.60+off),Vector3(0.112,1.36,0.96),0.033,shell)
				_plate(Vector3(x-side*0.066,1.34,z+1.60+off),Vector3(0.055,0.94,0.72),0.018,satin)
				_plate(Vector3(x-side*0.102,1.63,z+1.60+off),Vector3(0.025,0.027,0.64),0.008,accent)
				for j in range(3):
					_plate(Vector3(x-side*0.108,1.09+float(j)*0.13,z+1.59+off),Vector3(0.025,0.023,0.33+float(j)*0.08),0.008,brass)
		"vault":
			var vault_at := Vector3(x-side*0.051,1.37,z+2.02)
			_plate(Vector3(x,1.37,z+2.02),Vector3(0.09,1.94,2.10),0.030,satin)
			_ring(vault_at,0.67,0.71,brass)
			_ring(vault_at+Vector3(-side*0.031,0,0),0.52,0.54,accent)
			for i in range(8):
				var a := TAU*float(i)/8.0
				_plate(vault_at+Vector3(-side*0.040,cos(a)*0.82,sin(a)*0.82),Vector3(0.047,0.088,0.105),0.014,brass)
		"house":
			var console := Vector3(side*10.22,0,z+1.81)
			_plate(console+Vector3(0,0.47,0),Vector3(0.72,0.84,2.77),0.055,shell)
			_plate(console+Vector3(0,0.93,0),Vector3(0.83,0.08,2.91),0.023,brass)
			for i in range(3):
				var off := (float(i)-1.0)*0.9
				_plate(Vector3(x,1.42,console.z+off),Vector3(0.091,0.66,0.76),0.024,satin)
				_plate(Vector3(x-side*0.053,1.56,console.z+off),Vector3(0.035,0.037,0.49),0.009,accent)
			furnishings.append(Rect2(console.x-0.415,console.z-1.455,0.83,2.91))

func _ring(at: Vector3, inner: float, outer: float, mat: Material) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 40
	ring.ring_segments = 8
	var model := _model(at,ring,mat)
	model.rotation_degrees.z = 90.0

func _gate(door: Vector2, title: String, accent: Material, tint: String) -> void:
	var side := signf(door.x)
	for edge in [-1.0,1.0]:
		# Pillars are outside the 2.60 m clear opening.
		_box(Vector3(door.x,1.39,door.y+edge*(PORTAL_HALF_WIDTH+0.07)),Vector3(0.27,2.78,0.14),brass)
		_box(Vector3(door.x-side*0.148,1.40,door.y+edge*(PORTAL_HALF_WIDTH+0.07)),Vector3(0.021,2.48,0.029),accent)
	_box(Vector3(door.x,2.94,door.y),Vector3(0.28,0.31,2.88),shell)
	_label(title,Vector3(door.x-side*0.157,2.93,door.y),-side*90.0,tint,0.00255)

func _court_feature(accent: Material) -> void:
	# The endcap reads as a lounge, with a fabricated back-lit skyline motif.
	var cut_sizes := [0.48,0.72,1.06,0.84,1.31,0.91,1.19,0.76,0.55]
	for i in range(cut_sizes.size()):
		var x: float = (i-4.0)*0.56
		var h: float = cut_sizes[i]
		_box(Vector3(x,0.62+h*0.5,45.036),Vector3(0.39,h,0.051),shell)
		_box(Vector3(x,0.65+h*0.5,44.998),Vector3(0.072,h-0.05,0.026),accent)
	_box(Vector3(0,0.59,45.00),Vector3(5.44,0.034,0.028),brass)
	_light(Vector3(0,2.65,43.4),"#91dbe5",1.35,3.60)

func _bench(at: Vector3, along_x: bool) -> void:
	var size := Vector3(2.42,0.41,0.68) if along_x else Vector3(0.68,0.41,2.42)
	var back := Vector3(2.44,0.67,0.14) if along_x else Vector3(0.14,0.67,2.44)
	var against := Vector3(0,0,0.257) if along_x else Vector3(signf(at.x)*0.257,0,0)
	_box(at+Vector3(0,0.222,0),size,shell)
	_box(at+against+Vector3(0,0.75,0),back,chairs)
	_box(at+Vector3(0,0.464,0),Vector3(size.x*0.96,0.11,size.z*0.96),chairs)
	furnishings.append(Rect2(at.x-size.x*0.5,at.z-size.z*0.5,size.x,size.z))

func _wall(rect: Rect2) -> void:
	var at := rect.get_center()
	_box(Vector3(at.x,1.8,at.y),Vector3(rect.size.x,3.6,rect.size.y),shell)
	_box(Vector3(at.x,0.116,at.y),Vector3(rect.size.x+0.021,0.185,rect.size.y+0.021),brass)
	footprint_walls.append(rect)

func _box(at: Vector3, size: Vector3, mat: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	_model(at,shape,mat)

func _plate(at: Vector3, size: Vector3, bevel: float, mat: Material) -> void:
	_model(at,Machined.chamfered(size,bevel),mat)

func _model(at: Vector3, shape: Mesh, mat: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.material_override = mat
	model.position = at
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	return model

func _material(hex: String, metal: float, rough: float, energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = rough
	mat.metallic = metal
	mat.emission_enabled = energy > 0.0
	mat.emission = Color(hex)
	mat.emission_energy_multiplier = energy
	return mat

func _label(value: String, at: Vector3, yaw: float, tint: String, size: float) -> void:
	var label := Label3D.new()
	label.text = value
	label.position = at
	label.rotation_degrees.y = yaw
	label.modulate = Color(tint)
	label.font_size = 64
	label.pixel_size = size
	label.outline_size = 4
	add_child(label)

func _light(at: Vector3, tint: String, energy: float, spread: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(tint)
	lamp.light_energy = energy
	lamp.omni_range = spread
	lamp.shadow_enabled = false
	add_child(lamp)
	lamps.append(lamp)

func route_to(key: String, bay: int = 0) -> PackedVector3Array:
	var door: Vector2 = PORTALS[key]
	var pad: Vector3 = PADS[key][bay]
	var into_room := 41.43 if key == "court" else door.y
	return PackedVector3Array([Vector3(0,0,8.75),Vector3(0,0,into_room),Vector3(pad.x,0,into_room),pad])

func smoke(legacy_walls: Array[Rect2], legacy_furniture: Array[Rect2]) -> void:
	var obstructions := footprint_walls.duplicate()
	obstructions.append_array(furnishings)
	obstructions.append_array(legacy_walls)
	obstructions.append_array(legacy_furniture)
	for id in NEW_ROOMS:
		var bounds: Rect2 = NEW_ROOMS[id]
		assert(not GRAND_SPINE.intersects(bounds))
		for other in NEW_ROOMS:
			if other != id:
				assert(not bounds.intersects(NEW_ROOMS[other]))
		for bay in range(PADS[id].size()):
			var route := route_to(id,bay)
			var at := route[-1]
			assert(bounds.grow(-ROUTE_RADIUS).has_point(Vector2(at.x,at.z)))
			for i in range(route.size()-1):
				# Maximum 5 cm centerline spacing; envelope covers a human-scale actor.
				var points := maxi(1,ceili(route[i].distance_to(route[i+1])/0.05))
				for j in range(points+1):
					var p := route[i].lerp(route[i+1],float(j)/float(points))
					for rect in obstructions:
						assert(not rect.grow(ROUTE_RADIUS).has_point(Vector2(p.x,p.z)),
							"Blocked masterplan approach: %s at %s" % [id,p])
	assert(lamps.size() == 7)
	for lamp in lamps:
		assert(not lamp.shadow_enabled and lamp.omni_range < 3.7)
	print("MASTERPLAN SMOKE PASS: five reserved rooms and ten unobstructed bays on one footprint")
