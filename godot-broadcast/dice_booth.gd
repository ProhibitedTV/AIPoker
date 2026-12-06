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
var cup_bands: Array[StandardMaterial3D] = []
var matches: Array[MeshInstance3D] = []
var placards: Array[Label3D] = []
var match_face := 0
const SEAT_COLORS := [Color("#86edd8"), Color("#ffd18d")]

func _ready() -> void:
	var cap := CylinderMesh.new()
	cap.top_radius = 0.025
	cap.bottom_radius = 0.032
	cap.height = 0.064
	cap.radial_segments = 20
	var cup_shell := StandardMaterial3D.new()
	cup_shell.albedo_color = Color("#263246")
	cup_shell.metallic = 0.48
	cup_shell.roughness = 0.39
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 0.0288
	band_mesh.bottom_radius = 0.0299
	band_mesh.height = 0.013
	band_mesh.radial_segments = 20
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.0225
	ring_mesh.outer_radius = 0.025
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	var ring_ink := StandardMaterial3D.new()
	ring_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_ink.albedo_color = Color("#f4c66f")
	var plaque := Label3D.new()
	plaque.text = "BLUFF BOOTH  /  04"
	plaque.font_size = 32
	plaque.pixel_size = 0.00053
	plaque.outline_size = 2
	plaque.modulate = Color("#f3c890")
	plaque.position = Vector3(0, 0.487, 0.192)
	add_child(plaque)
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
		mat.albedo_color = SEAT_COLORS[side]
		mat.roughness = 0.39
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.12
		var cup := MeshInstance3D.new()
		cup.mesh = cap
		cup.material_override = cup_shell
		cup.position = Vector3(x, 0.541, 0.04)
		cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cup)
		cups.append(cup)
		var band := MeshInstance3D.new()
		var band_ink := StandardMaterial3D.new()
		band_ink.albedo_color = SEAT_COLORS[side].darkened(0.35)
		band_ink.emission_enabled = true
		band_ink.emission = SEAT_COLORS[side]
		band_ink.emission_energy_multiplier = 0.1
		band.mesh = band_mesh
		band.material_override = band_ink
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cup.add_child(band)
		cup_bands.append(band_ink)
		var nameplate := Label3D.new()
		nameplate.font_size = 28
		nameplate.pixel_size = 0.00046
		nameplate.outline_size = 3
		nameplate.modulate = SEAT_COLORS[side]
		nameplate.rotation_degrees.x = -90
		nameplate.position = Vector3(x, 0.501, 0.147)
		add_child(nameplate)
		placards.append(nameplate)
		for i in range(3):
			var die := MeshInstance3D.new()
			die.mesh = die_mesh
			die.material_override = mat
			die.position = Vector3(x + (i - 1) * 0.043, 0.528, 0.095)
			add_child(die)
			die.hide()
			dice.append(die)
			var ring := MeshInstance3D.new()
			ring.mesh = ring_mesh
			ring.material_override = ring_ink
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.position = Vector3(die.position.x, 0.504, die.position.z)
			add_child(ring)
			ring.hide()
			matches.append(ring)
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

static func _whole(value: Variant, lower: int, upper: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= lower and value <= upper and floor(float(value)) == value

static func valid_reveal(frame: Dictionary) -> bool:
	if frame.get("settled") != true or frame.get("note") != "reveal":
		return false
	var seat: Variant = frame.get("seat")
	var opponent: Variant = frame.get("opponent")
	var caller: Variant = frame.get("actor")
	var bidder: Variant = frame.get("bidder")
	if not _whole(seat, 0, 3) or not _whole(opponent, 0, 3) or seat == opponent:
		return false
	if not _whole(caller, 0, 3) or not _whole(bidder, 0, 3) or caller not in [seat,opponent] or bidder not in [seat,opponent] or caller == bidder:
		return false
	var bid: Variant = frame.get("bid")
	var rolls: Variant = frame.get("rolls")
	if not bid is Array or bid.size() != 2 or not _whole(bid[0], 1, 6) or not _whole(bid[1], 1, 6):
		return false
	if not rolls is Array or rolls.size() != 2:
		return false
	var hits := 0
	for hand in rolls:
		if not hand is Array or hand.size() != 3:
			return false
		for face in hand:
			if not _whole(face, 1, 6):
				return false
			hits += int(face == bid[1])
	var found: Variant = frame.get("found")
	var winner: Variant = frame.get("winner")
	return _whole(found, 0, 6) and _whole(winner, 0, 3) and found == hits and winner == (bidder if hits >= bid[0] else caller)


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

func present(raw: Variant, face: int, names: Array[String], active: int, winner: int) -> void:
	show_rolls(raw)
	match_face = face
	for i in range(matches.size()):
		matches[i].visible = face > 0 and shown[i] == face
	for i in range(placards.size()):
		var label := names[i] if names.size() == 2 else ""
		if placards[i].text != label:
			placards[i].text = label
		cup_bands[i].emission_energy_multiplier = 0.7 if i == active or i == winner else 0.1

func clear_presentation() -> void:
	if match_face == 0 and placards[0].text.is_empty() and placards[1].text.is_empty():
		return
	var empty: Array[String] = []
	present(null, 0, empty, -1, -1)
