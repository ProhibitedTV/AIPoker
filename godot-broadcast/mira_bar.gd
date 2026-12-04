extends Node3D
## Original geometry for the lounge's service unit. No extra render pass or light.

var arm: Node3D
var head: Node3D
var glass: StandardMaterial3D

func _ready() -> void:
	var slate := _material("#30283a", 0.30)
	var stone := _material("#171a2c", 0.33)
	var peach := _material("#caa07b", 0.43)
	var amber := _material("#ffb977", 0.40, 0.7)
	var lavender := _material("#ca9be3", 0.36, 0.6)
	glass = _material("#88ebfc", 0.37, 0.6)
	_block(self, Vector3(0,0.51,0.22), Vector3(2.25,1.02,0.57), slate)
	_block(self, Vector3(0,1.06,0.21), Vector3(2.40,0.12,0.69), stone)
	_block(self, Vector3(0,0.91,0.516), Vector3(2.13,0.013,0.018), lavender)
	_block(self, Vector3(0,0.21,0.515), Vector3(2.13,0.021,0.013), peach)
	for x in [-0.99, -0.81, -0.62, -0.43, 0.43, 0.62, 0.81, 0.99]:
		_block(self, Vector3(x,0.55,0.512), Vector3(0.015,0.50,0.024), peach)
	for i in range(5):
		var x := -0.94 + float(i) * 0.18
		_block(self, Vector3(x,1.20,0.03),Vector3(0.10,0.16 + (i%3)*0.048,0.09), purple_or_amber(i,lavender,amber))
		_block(self, Vector3(x,1.32 +(i%3)*0.024,0.03),Vector3(0.04,0.04,0.05),peach)
	_block(self,Vector3(0.32,1.33,-0.20), Vector3(0.47,0.58,0.26), slate)
	_block(self,Vector3(0.32,1.48,-0.035), Vector3(0.22,0.035,0.032), lavender)
	head = Node3D.new()
	add_child(head)
	head.position = Vector3(0.32,1.80,-0.20)
	_block(head,Vector3.ZERO,Vector3(0.34,0.31,0.29),peach)
	_block(head,Vector3(0,0.015,0.15),Vector3(0.30,0.115,0.032),stone)
	for x in [-0.084,0.084]:
		_block(head,Vector3(x,0.018,0.176),Vector3(0.081,0.018,0.018),lavender)
	_block(head,Vector3(-0.153,0.19,-0.005),Vector3(0.031,0.19,0.026),amber)
	arm = Node3D.new()
	add_child(arm)
	arm.position = Vector3(0.57,1.55,-0.17)
	_block(arm,Vector3(0.08,-0.13,0.108),Vector3(0.093,0.36,0.11),slate).rotation.x = OPT_ARM_ANGLE
	_block(arm,Vector3(0.10,-0.26,0.23),Vector3(0.092,0.103,0.22),peach)
	_block(arm,Vector3(0.10,-0.23,0.36),Vector3(0.064,0.13,0.077),amber)
	_block(self,Vector3(0.67,1.18,0.31),Vector3(0.12,0.12,0.12),glass)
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
	glass.emission_energy_multiplier = 0.55 + 0.65 * serve

func _block(parent: Node3D, at: Vector3, dims: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dims
	var item := MeshInstance3D.new()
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
