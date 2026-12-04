extends Node3D
## Five pooled rigid bodies. Their isolated tabletop never changes pot state.

const MAX_CHIPS := 5
const RELEASE := 0.98
const END := 2.80
const TOP := 0.929
const TABLE_LAYER := 1 << 16
const CHIP_LAYER := 1 << 17
var chips: Array[RigidBody3D] = []
var tabletop: StaticBody3D
var rim: StandardMaterial3D
var origin := Vector3.ZERO
var age := -1.0
var amount := 0
var launched := 0
var impacts := 0
var settled := false

func build() -> void:
	_build_table_collider()
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.56
	physics_material.bounce = 0.22
	var solid := CylinderShape3D.new()
	solid.radius = 0.038
	solid.height = 0.015
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("#17202f")
	body.metallic = 0.34
	body.roughness = 0.35
	rim = StandardMaterial3D.new()
	rim.emission_enabled = true
	rim.emission_energy_multiplier = 0.46
	rim.roughness = 0.43
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#ded2bf")
	metal.roughness = 0.32
	metal.metallic = 0.31
	var sides := _cylinder(0.038,0.012)
	var ring := _cylinder(0.0375,0.004)
	var insert := _cylinder(0.027,0.003)
	var tick := BoxMesh.new()
	tick.size = Vector3(0.010,0.002,0.006)
	for i in range(MAX_CHIPS):
		var token := RigidBody3D.new()
		token.freeze = true
		token.collision_layer = 0
		token.collision_mask = 0
		token.mass = 0.014
		token.linear_damp = 0.45
		token.angular_damp = 2.0
		token.continuous_cd = true
		token.contact_monitor = true
		token.max_contacts_reported = 4
		token.physics_material_override = physics_material
		var hull := CollisionShape3D.new()
		hull.shape = solid
		token.add_child(hull)
		token.body_entered.connect(_chip_impact)
		add_child(token)
		chips.append(token)
		_part(token,sides,Vector3.ZERO,body)
		_part(token,ring,Vector3(0,0.005,0),rim)
		_part(token,insert,Vector3(0,0.0067,0),body)
		for mark in range(4):
			var angle := TAU * mark * 0.25
			var p := Vector3(cos(angle),0,sin(angle))
			_part(token,tick,p*0.034+Vector3(0,0.009,0),metal).rotation.y = -angle
		token.hide()

static func level(verb: String, wager: int, previous_pot: int, big_blind: int) -> int:
	if wager <= 0 or big_blind <= 0 or not verb in ["bet","raise","all_in"]:
		return 0
	if verb == "all_in":
		return MAX_CHIPS
	var gate := maxi(2 * big_blind, ceili(maxi(0,previous_pot) * 0.25))
	if wager < gate:
		return 0
	return MAX_CHIPS if wager >= gate*2 else 3

func trigger(from: Vector3, count: int, tone: Color) -> void:
	clear()
	if count < 1:
		return
	amount = clampi(count,1,MAX_CHIPS)
	origin = from
	origin.y = TOP + 0.038
	impacts = 0
	age = 0.0
	rim.albedo_color = tone
	rim.emission = tone

func clear() -> void:
	settled = false
	age = -1.0
	amount = 0
	launched = 0
	impacts = 0
	for token in chips:
		token.hide()
		token.freeze = true
		token.collision_layer = 0
		token.collision_mask = 0
		token.linear_velocity = Vector3.ZERO
		token.angular_velocity = Vector3.ZERO

func tick(delta: float) -> void:
	if age < 0.0:
		return
	age += maxf(delta,0.0)
	if age >= END:
		# End the close-up, not the object lifetime. The same pool stays
		# visible and may finish settling under Jolt in the wide shot.
		age = -1.0
		amount = 0
		settled = true
		return
	# Only the release impulses are authored. Gravity and contacts move the chips.
	if launched < amount and age >= RELEASE + launched * 0.068:
		_launch(launched)
		launched += 1

func _launch(index: int) -> void:
	var token := chips[index]
	var mirror_x := signf(origin.x)
	var mirror_z := signf(origin.z)
	var spread := float(index) - (amount - 1) * 0.5
	var launch_offset := Vector3(
		mirror_x * (0.054 + posmod(index,2) * 0.078),0.007*index,-mirror_z * (0.015 + 0.053*index))
	var heading := Vector3(mirror_x * (0.37 + spread * 0.070),0,-mirror_z * (0.47 - spread * 0.063))
	token.position = origin + launch_offset
	token.rotation = Vector3(0.05*spread,0.63*index,-0.06*spread)
	token.collision_layer = CHIP_LAYER
	token.collision_mask = TABLE_LAYER | CHIP_LAYER
	token.visible = true
	token.freeze = false
	token.sleeping = false
	token.linear_velocity = heading + Vector3(0,0.32 + posmod(index,3)*0.062,0)
	token.angular_velocity = Vector3(0.8*spread,3.8+0.51*index,-0.56*spread)

func _chip_impact(body: Node) -> void:
	if body == tabletop and age >= 0.0:
		impacts += 1

func _build_table_collider() -> void:
	tabletop = StaticBody3D.new()
	add_child(tabletop)
	tabletop.collision_layer = TABLE_LAYER
	tabletop.collision_mask = CHIP_LAYER
	var surface := PhysicsMaterial.new()
	surface.friction = 0.64
	surface.bounce = 0.11
	tabletop.physics_material_override = surface
	var outline := PackedVector3Array()
	for i in range(48):
		var angle := TAU * i / 48.0
		# Invisible contact skin compensates for the solver’s small contact compression.
		var edge := Vector3(cos(angle)*2.62,TOP + 0.001,sin(angle)*1.345)
		outline.append(edge)
		outline.append(edge-Vector3(0,0.085,0))
	var hull := ConvexPolygonShape3D.new()
	hull.points = outline
	var shape := CollisionShape3D.new()
	shape.shape = hull
	tabletop.add_child(shape)

func visible_chips() -> int:
	var count := 0
	for token in chips:
		count += int(token.visible)
	return count

func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 18
	mesh.rings = 1
	return mesh

func _part(parent: Node3D, mesh: Mesh, point: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = point
	return part
