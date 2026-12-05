extends Node3D
## Original geometry for the lounge's service unit. No extra render pass or light.

const Machined = preload("res://machined_shell.gd")
const Finish = preload("res://surface_finish.gd")

var arm: Node3D
var head: Node3D
var glass: StandardMaterial3D

func _ready() -> void:
	var slate := Finish.apply(_material("#30283a", 0.58),"metal")
	var stone := Finish.apply(_material("#171a2c", 0.06),"rubber")
	var peach := Finish.apply(_material("#9c806b", 0.70),"metal")
	var amber := _material("#ffb977", 0.40, 0.25)
	var lavender := _material("#ca9be3", 0.36, 0.22)
	glass = _material("#507b87", 0.25, 0.18)
	glass.roughness = 0.18
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.8
	_block(self, Vector3(0,0.51,0.22), Vector3(2.25,1.02,0.57), slate)
	_block(self, Vector3(0,1.06,0.21), Vector3(2.40,0.12,0.69), stone)
	_block(self, Vector3(0,0.91,0.516), Vector3(2.13,0.013,0.018), lavender)
	_block(self, Vector3(0,0.21,0.515), Vector3(2.13,0.021,0.013), peach)
	for x in [-0.99, -0.81, -0.62, -0.43, 0.43, 0.62, 0.81, 0.99]:
		_block(self, Vector3(x,0.55,0.512), Vector3(0.015,0.50,0.024), peach)
	for i in range(5):
		var x := -0.94 + float(i) * 0.18
		var height := 0.15 + (i%3)*0.035
		_vessel(self,Vector3(x,1.12+height*0.5,0.03),0.044,0.044,height,slate)
		_vessel(self,Vector3(x,1.14+height,0.03),0.019,0.044,0.04,peach)
		_vessel(self,Vector3(x,1.18+height,0.03),0.019,0.019,0.04,purple_or_amber(i,lavender,amber))
		_vessel(self,Vector3(x,1.20,0.03),0.045,0.045,0.045,peach)
	_block(self,Vector3(0.32,1.33,-0.20), Vector3(0.47,0.58,0.26), slate,0.05)
	_block(self,Vector3(0.32,1.42,-0.058), Vector3(0.32,0.19,0.055), peach,0.018)
	_block(self,Vector3(0.32,1.42,-0.023), Vector3(0.25,0.12,0.028), stone,0.010)
	for i in range(4):
		_block(self,Vector3(0.255+i*0.043,1.411,-0.001),Vector3(0.019,0.036,0.013),lavender if i%2==0 else amber,0.004)
	for side in [-1.0,1.0]:
		var shoulder := _block(self,Vector3(0.32+side*0.232,1.47,-0.135),Vector3(0.13,0.17,0.18),peach,0.025)
		shoulder.rotation.z = side*0.25
		for rib in range(3):
			_block(self,Vector3(0.32+side*0.112,1.541-rib*0.026,0.0),Vector3(0.041,0.008,0.018),stone,0.002)
	_block(self,Vector3(0.32,1.48,-0.035), Vector3(0.22,0.035,0.032), lavender)
	head = Node3D.new()
	add_child(head)
	head.position = Vector3(0.32,1.80,-0.20)
	_block(head,Vector3.ZERO,Vector3(0.34,0.31,0.29),peach,0.039)
	# Low service cap, recessed brow and rear neck bellows follow the head rig.
	_block(head,Vector3(0,0.148,0.008),Vector3(0.386,0.063,0.329),slate,0.018)
	_block(head,Vector3(0,0.090,0.150),Vector3(0.32,0.033,0.07),peach,0.008)
	for rib in range(3):
		_block(head,Vector3(0,-0.18-rib*0.018,-0.018),Vector3(0.142,0.012,0.15),stone,0.004)
	for x in [-0.15,0.15]:
		_block(head,Vector3(x,-0.031,-0.13),Vector3(0.034,0.15,0.034),slate,0.007)
	_block(head,Vector3(0,0.015,0.15),Vector3(0.30,0.115,0.032),stone,0.012)
	for x in [-0.084,0.084]:
		_block(head,Vector3(x,0.019,0.170),Vector3(0.087,0.049,0.029),slate,0.010)
		_block(head,Vector3(x,0.018,0.187),Vector3(0.063,0.017,0.018),lavender,0.004)
		var cheek := _block(head,Vector3(x*1.30,-0.075,0.148),Vector3(0.066,0.050,0.043),slate,0.012)
		cheek.rotation.z = signf(x)*0.22
		for port in range(2):
			_block(head, Vector3(x*1.77,0.073-port*0.033,0.109),Vector3(0.032,0.012,0.037),amber,0.004)
	_block(head,Vector3(0,-0.119,0.120),Vector3(0.102,0.045,0.063),stone,0.013)
	_block(head,Vector3(-0.153,0.19,-0.005),Vector3(0.031,0.19,0.026),amber)
	arm = Node3D.new()
	add_child(arm)
	arm.position = Vector3(0.57,1.55,-0.17)
	_block(arm,Vector3(0.08,-0.13,0.108),Vector3(0.093,0.36,0.11),slate).rotation.x = OPT_ARM_ANGLE
	_block(arm,Vector3(0.10,-0.26,0.23),Vector3(0.092,0.103,0.22),peach,0.021)
	_block(arm,Vector3(0.10,-0.23,0.36),Vector3(0.064,0.13,0.077),amber)
	_vessel(self,Vector3(0.67,1.184,0.31),0.052,0.045,0.12,glass)
	_vessel(self,Vector3(0.67,1.246,0.31),0.053,0.053,0.006,peach)
	# Counter edge and inset work mat are subdued, non-emissive contact surfaces.
	_block(self,Vector3(0.40,1.124,0.29),Vector3(0.91,0.009,0.34),stone,0.003)
	_block(self,Vector3(0,1.09,0.558),Vector3(2.28,0.014,0.012),peach,0.003)
	var signboard := Label3D.new()
	signboard.text = "MIRA-7  /  SYNTH BAR"
	signboard.font_size = 42
	signboard.pixel_size = 0.0032
	signboard.modulate = Color("#f3cee7")
	signboard.outline_size = 5
	signboard.position = Vector3(0.0,0.68,0.55)
	signboard.no_depth_test = false
	add_child(signboard)

const OPT_ARM_ANGLE := -0.74

func pose(age: float, tint: Color) -> void:
	var t := clampf(age,0.0,2.25)
	var serve := sin(PI * t / 2.25) if age >= 0.0 and age < 2.25 else 0.0
	arm.rotation.x = 0.44 * serve
	arm.rotation.z = -0.12 * serve
	head.rotation.x = 0.14 * serve
	glass.emission = tint if age >= 0.0 else Color("#88ebfc")
	glass.emission_energy_multiplier = 0.10 + 0.18 * serve

func _vessel(parent: Node3D, at: Vector3, top: float, bottom: float, height: float, mat: Material) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = 24
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	item.position = at

func _block(parent: Node3D, at: Vector3, dims: Vector3, mat: Material, chamfer := 0.0) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	if chamfer > 0.0:
		item.mesh = Machined.chamfered(dims,chamfer)
	else:
		var mesh := BoxMesh.new()
		mesh.size = dims
		item.mesh = mesh
	item.material_override = mat
	item.position = at
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func _material(color: String, metal: float, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.metallic = metal
	mat.roughness = 0.39
	mat.emission_enabled = glow > 0.0
	mat.emission = Color(color)
	mat.emission_energy_multiplier = glow
	return mat

func purple_or_amber(index: int, purple: Material, amber: Material) -> Material:
	return purple if index % 2 == 0 else amber
