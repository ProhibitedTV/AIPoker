extends Node3D
## Lounge furniture and public reveal only. The engine owns every die.

const Shell := preload("res://machined_shell.gd")
var dice: Array[Node3D] = []
const PIP_LAYOUTS := [[], [3], [0,6], [0,3,6], [0,2,4,6], [0,2,3,4,6], [0,1,2,4,5,6]]
const PIP_SPOTS := [Vector2(-1,-1),Vector2(-1,0),Vector2(-1,1),Vector2.ZERO,
	Vector2(1,-1),Vector2(1,0),Vector2(1,1)]
var pips: Array[Array] = []
var shown: Array[int] = [0,0,0,0,0,0]
var cups: Array[MeshInstance3D] = []

func _ready() -> void:
	var cap := CylinderMesh.new()
	cap.top_radius = 0.025
	cap.bottom_radius = 0.032
	cap.height = 0.064
	cap.radial_segments = 20
	var die_mesh := Shell.chamfered(Vector3(0.038, 0.038, 0.038), 0.0045)
	var pip_mesh := CylinderMesh.new()
	pip_mesh.top_radius = 0.0028
	pip_mesh.bottom_radius = 0.0028
	pip_mesh.height = 0.0007
	pip_mesh.radial_segments = 12
	var pip_ink := StandardMaterial3D.new()
	pip_ink.albedo_color = Color("#0e1723")
	pip_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in range(2):
		var x := -0.079 if side == 0 else 0.079
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#a1f6de") if side == 0 else Color("#ffd392")
		mat.roughness = 0.39
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.12
		var cup := MeshInstance3D.new()
		cup.mesh = cap
		cup.material_override = mat
		cup.position = Vector3(x, 0.541, 0.04)
		cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cup)
		cups.append(cup)
		for i in range(3):
			var die := MeshInstance3D.new()
			die.mesh = die_mesh
			die.material_override = mat
			die.position = Vector3(x + (i - 1) * 0.043, 0.528, 0.095)
			add_child(die)
			die.hide()
			dice.append(die)
			var dots: Array[MeshInstance3D] = []
			for spot: Vector2 in PIP_SPOTS:
				var pip := MeshInstance3D.new()
				pip.mesh = pip_mesh
				pip.material_override = pip_ink
				pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pip.position = Vector3(spot.x * 0.011, 0.0195, spot.y * 0.011)
				die.add_child(pip)
				dots.append(pip)
			pips.append(dots)

func show_rolls(raw: Variant) -> void:
	var visible_rolls: bool = raw is Array and raw.size() == 2
	for i in range(dice.size()):
		var row: Variant = raw[0 if i < 3 else 1] if visible_rolls else null
		var value: Variant = row[i % 3] if row is Array and row.size() == 3 else null
		var valid: bool = (value is int or value is float) and value >= 1 and value <= 6 and value == int(value)
		var face := int(value) if valid else 0
		if shown[i] == face:
			continue
		shown[i] = face
		dice[i].visible = valid
		for j in range(pips[i].size()):
			pips[i][j].visible = j in PIP_LAYOUTS[face]
