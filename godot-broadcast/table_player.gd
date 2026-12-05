extends Node3D
## Original seated shells responding to public turn and action cues.

const Chassis = preload("res://android_chassis.gd")
const Machined = preload("res://machined_shell.gd")
const Finish = preload("res://surface_finish.gd")
const FootstepClock = preload("res://footstep_clock.gd")
const SHELLS := ["#433233", "#283c43", "#412940", "#2d364e"]
const INLAYS := ["#946147", "#52757a", "#874d76", "#52678c"]
const SIGNALS := ["#ff9b53", "#67f2dd", "#fc81d2", "#7eb9ff"]
const WIDTHS := [1.12, 0.91, 0.96, 1.04]
const LEAN := [0.17, 0.12, 0.21, 0.15]
var profile := 0
var pose_amount := 0.0
var chair: Node3D
var pelvis: MeshInstance3D
var body_skin: MeshInstance3D
var body_armor: MeshInstance3D
var legs: Dictionary = {}
var traveling := false
var torso: Node3D
var helmet: Node3D
var right_forearm: Node3D
var left_forearm: Node3D
var arms := {}
var transfer := -1.0
var reaction := ""
var reaction_age := 0.0
var transfer_side := 1
var transfer_chip: MeshInstance3D
var chip_start := Vector3.ZERO
var chip_end := Vector3.ZERO
var shell: StandardMaterial3D
var inlay: StandardMaterial3D
var signal_ink: StandardMaterial3D
var joint: StandardMaterial3D
var wear_ink: StandardMaterial3D
var visor: StandardMaterial3D
var trim: StandardMaterial3D
var gasket: StandardMaterial3D

func build(index: int) -> void:
	profile = index
	# Anodized shell, satin armor and exposed steel catch the same lighting differently.
	shell = Finish.apply(_material(SHELLS[index], [0.44,0.37,0.49,0.41][index], [0.57,0.72,0.47,0.66][index]),"metal")
	inlay = Finish.apply(_material(INLAYS[index], [0.43,0.31,0.48,0.37][index], [0.62,0.62,0.49,0.64][index]),"metal")
	signal_ink = _material(SIGNALS[index], 0.55, 0.16)
	signal_ink.emission_enabled = true
	signal_ink.emission = Color(SIGNALS[index])
	signal_ink.emission_energy_multiplier = 0.24
	if "--cast-leds-off" in OS.get_cmdline_user_args():
		signal_ink.emission_enabled = false
		signal_ink.albedo_color = Color("#131923")
	joint = Finish.apply(_material("#151923", 0.87, 0.0),"rubber")
	# Opaque smoky glass retains the sealed face and avoids alpha sorting.
	visor = _material("#101b25", 0.15, 0.28)
	visor.clearcoat_enabled = true
	visor.clearcoat = 0.85
	visor.clearcoat_roughness = 0.12
	trim = Finish.apply(_material(["#b8886a","#7bada8","#957d9f","#8797ba"][index],0.40,0.73),"metal")
	gasket = Finish.apply(_material("#0f1522",0.89,0.0),"rubber")
	wear_ink = _material(["#c39c70","#8bafb1","#aa82ac","#9ba8bd"][index],0.52,0.55)
	_build_chair()
	torso = Node3D.new()
	add_child(torso)
	torso.position.y = 0.64
	_build_body()
	helmet = Node3D.new()
	torso.add_child(helmet)
	helmet.position = Vector3(0,0.77,-0.025)
	_build_helmet()
	_build_signature()
	_build_hardware()
	_build_silhouette()
	_build_chip()

func update_pose(active: bool, elapsed: float, delta: float) -> void:
	if traveling:
		return
	var blend := 1.0 - exp(-7.0 * clampf(delta,0,0.25))
	pose_amount = lerpf(pose_amount, 1.0 if active else 0.0, blend)
	if transfer >= 0.0:
		transfer += delta
		if transfer >= 1.50:
			cancel_transfer()
	if not reaction.is_empty():
		reaction_age += delta
		if reaction_age >= 0.95:
			reaction = ""
	apply_pose(elapsed)

func apply_pose(elapsed: float) -> void:
	var breathe := sin(elapsed * 1.34 + profile * 1.51)
	torso.rotation.x = -0.035 - LEAN[profile] * pose_amount + breathe * 0.009
	helmet.rotation.x = -0.10 - 0.12 * pose_amount
	helmet.rotation.y = sin(elapsed * 0.52 + profile * 1.8) * 0.085 * (1.0 - pose_amount)
	helmet.rotation.z = 0.0
	right_forearm.rotation = Vector3.ZERO
	left_forearm.rotation = Vector3.ZERO
	match profile:
		0: # Atlas plants a wrist and dips the heavy mask.
			right_forearm.rotation.x = 0.18 * pose_amount
			helmet.rotation.x -= 0.085 * pose_amount
		1: # Vega tracks the board with a restrained sideways scan.
			helmet.rotation.y += 0.23 * pose_amount
			left_forearm.rotation.y = -0.12 * pose_amount
		2: # Nova cants the hood and opens one hand.
			helmet.rotation.z -= 0.19 * pose_amount
			left_forearm.rotation.z = 0.27 * pose_amount
		3: # Echo turns toward an imagined channel and raises the receiver wrist.
			helmet.rotation.y -= 0.18 * pose_amount
			right_forearm.rotation.x = -0.32 * pose_amount

	if not reaction.is_empty():
		var beat := sin(PI * clampf(reaction_age / 0.95, 0.0, 1.0))
		if reaction == "check":
			helmet.rotation.x -= 0.34 * beat
		elif reaction == "fold":
			helmet.rotation.y += 0.31 * beat
			torso.rotation.x += 0.12 * beat
	_pose_hands(elapsed)

func pose_orbit_stride(distance: float, stand: float, moving: float) -> void:
	traveling = true
	cancel_transfer()
	var cycle := distance / FootstepClock.STRIDE_METRES
	var bounce := (1.0-cos(cycle*TAU*2.0))*0.012*moving
	torso.position.y = lerpf(0.64,0.91,stand) + bounce
	pelvis.position.y = torso.position.y-0.07
	torso.rotation = Vector3(lerpf(-0.15,-0.01,stand), sin(cycle*TAU)*0.09*moving, 0)
	helmet.rotation = Vector3(-0.05,0,0)
	for side in [-1,1]:
		var leg: Dictionary = legs[side]
		var phase := fposmod(cycle + (0.5 if side == 1 else 0.0), 1.0)
		var swing := clampf((phase-0.58)/0.42,0,1)
		var fore := lerpf(-0.33, 0.33, phase/0.58) if phase < 0.58 else lerpf(0.33,-0.33,swing)
		var lift := sin(PI*swing)*0.115*moving
		var hip: Vector3 = leg["hip"].lerp(Vector3(0.14*side,torso.position.y-0.072,0),stand)
		var knee: Vector3 = leg["knee"].lerp(Vector3(0.16*side,0.48+lift*0.35,-0.10+fore*0.39*moving),stand)
		var ankle: Vector3 = leg["ankle"].lerp(Vector3(0.17*side,0.14+lift,fore*moving),stand)
		var boot: Vector3 = leg["boot"].lerp(Vector3(0.17*side,0.075+lift,fore*moving-0.05),stand)
		_set_segment(leg["thigh"], hip, knee)
		_set_segment(leg["shin"], knee, ankle)
		leg["cap"].position = knee
		leg["foot"].position = boot
		var arm: Dictionary = arms[side]
		var rig := left_forearm if side < 0 else right_forearm
		var elbow: Vector3 = arm["elbow"].lerp(Vector3(side*0.29,0.13, -fore*0.51*moving),stand)
		rig.position = elbow
		rig.rotation = Vector3(0.08*stand,0,0)
		var hand: Node3D = arm["hand"]
		hand.position = Vector3(arm["palm"]).lerp(Vector3(0,-0.23,-0.072),stand)
		hand.rotation = Vector3.ZERO
		_set_segment(arm["upper"],arm["shoulder"],elbow)
		_set_segment(arm["lower"],Vector3.ZERO,hand.position)
		arm["elbow_ball"].position = elbow

func pose_control_press(surface: Vector3, amount: float) -> float:
	# Solve a two-link reach in torso space, preserving the authored arm
	# lengths. The extended index fingertip (not the wrist) meets the switch.
	var arm: Dictionary = arms[1]
	var rig := right_forearm
	var hand: Node3D = arm["hand"]
	var reach := clampf(amount,0.0,1.0)
	var shoulder: Vector3 = arm["shoulder"]
	var rest_elbow: Vector3 = arm["elbow"]
	var upper_span := shoulder.distance_to(rest_elbow)
	var lower_span := Vector3(arm["palm"]).length()
	var fingertip_offset := Vector3(-0.011,-0.020,-0.112)
	var desired := surface-global_basis*fingertip_offset
	var wrist := torso.to_local(hand.global_position.lerp(desired,reach))
	var axis := wrist-shoulder
	var distance := clampf(axis.length(),absf(upper_span-lower_span)+0.005,upper_span+lower_span-0.004)
	axis = axis.normalized()
	wrist = shoulder+axis*distance
	var pole := Vector3(0.55,-1.0,0.10)
	var bend := (pole-axis*pole.dot(axis)).normalized()
	var along := (upper_span*upper_span-lower_span*lower_span+distance*distance)/(2.0*distance)
	var elbow := shoulder+axis*along+bend*sqrt(maxf(0.0,upper_span*upper_span-along*along))
	rig.position = elbow
	rig.rotation = Vector3.ZERO
	hand.position = wrist-elbow
	hand.basis = torso.global_basis.inverse()*global_basis
	var digits: Array[Node3D] = arm["digits"]
	var tips: Array[Node3D] = arm["tips"]
	for i in range(digits.size()):
		# Index stays extended. The remaining fingers lift away from the
		# switch enclosure instead of passing through its face.
		digits[i].rotation = Vector3(0.0 if i == 1 else 0.38,0,0)
		tips[i].rotation = Vector3.ZERO
	_set_segment(arm["upper"],shoulder,elbow)
	_set_segment(arm["lower"],Vector3.ZERO,hand.position)
	arm["elbow_ball"].position = elbow
	helmet.rotation.x = -0.05+0.16*reach
	return control_fingertip().distance_to(surface)

func control_fingertip() -> Vector3:
	var tip: Node3D = arms[1]["tips"][1]
	return tip.to_global(Vector3(0,-0.009,-0.011))

func boot_world_position(side: int) -> Vector3:
	var boot: Node3D = legs[side]["foot"]
	return boot.global_position

func _set_segment(node: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var axis := b-a
	node.position = (a+b)*0.5
	node.quaternion = Quaternion(Vector3.UP,axis.normalized())
	node.scale.y = axis.length()/float(node.get_meta("rest_span"))

func reset_orbit_stride() -> void:
	if not traveling:
		return
	pose_orbit_stride(0,0,0)
	traveling = false
	pose_amount = 0.0
	apply_pose(0)

func react(verb: String) -> void:
	reaction = verb
	reaction_age = 0.0

func _build_chip() -> void:
	var token := CylinderMesh.new()
	token.top_radius = 0.037
	token.bottom_radius = 0.037
	token.height = 0.012
	token.radial_segments = 22
	transfer_chip = _mesh(self,token,Vector3.ZERO,inlay)
	_taper(transfer_chip,Vector3(0,0.003,0),0.034,0.034,0.007,signal_ink)
	_taper(transfer_chip,Vector3(0,0.006,0),0.023,0.023,0.004,joint)
	transfer_chip.hide()

func trigger_transfer(start: Vector3, finish: Vector3) -> void:
	chip_start = to_local(start)
	chip_end = to_local(finish)
	transfer_side = -1 if chip_start.x < 0 else 1
	transfer = 0.0

func cancel_transfer() -> void:
	transfer = -1.0
	transfer_chip.hide()

func _build_hand(rig: Node3D, on_wrist: Vector3, side: int) -> Dictionary:
	var hand := Node3D.new()
	rig.add_child(hand)
	hand.position = on_wrist
	_oval(hand,Vector3(0,-0.006,-0.019),Vector3(0.048,0.026,0.052),joint)
	_box(hand,Vector3(0,0.019,-0.024),Vector3(0.069,0.018,0.071),inlay)
	_box(hand,Vector3(0,0.029,-0.009),Vector3(0.047,0.010,0.042),signal_ink)
	var digits: Array[Node3D] = []
	var tips: Array[Node3D] = []
	for digit in range(5):
		# The thumb opposes four separately articulated fingers.
		var pivot := Node3D.new()
		hand.add_child(pivot)
		pivot.position = Vector3((digit-1.5)*0.022,-0.011,-0.055) if digit < 4 else Vector3(-side*0.039,-0.006,-0.016)
		var span: float = [0.039,0.046,0.043,0.035,0.027][digit]
		_oval(pivot,Vector3.ZERO,Vector3(0.010,0.010,0.013),inlay)
		_box(pivot,Vector3(0,0,-span*0.48),Vector3(0.015,0.016,span),joint)
		var distal := Node3D.new()
		pivot.add_child(distal)
		distal.position.z = -span
		_oval(distal,Vector3(0,0,-0.011),Vector3(0.008,0.009,0.018),inlay)
		digits.append(pivot)
		tips.append(distal)
	return {"hand":hand, "palm":on_wrist, "digits":digits, "tips":tips}

func _pose_hands(t: float) -> void:
	for side in [-1,1]:
		var rig: Node3D = left_forearm if side < 0 else right_forearm
		var arm: Dictionary = arms[side]
		var hand: Node3D = arm["hand"]
		var rest: Vector3 = arm["elbow"]
		var shoulder: Vector3 = arm["shoulder"]
		var upper: MeshInstance3D = arm["upper"]
		var elbow_ball: MeshInstance3D = arm["elbow_ball"]
		rig.position = rest
		hand.position = arm["palm"]
		hand.rotation = Vector3.ZERO
		var grip := clampf(0.20 + pose_amount * (0.18 + profile * 0.045)
			+ sin(t * 2.1 + side + profile) * 0.045,0.0,1.0)
		if transfer >= 0.0 and side == transfer_side:
			var reach := smoothstep(0.07,0.45,transfer) * (1.0 - smoothstep(1.00,1.48,transfer))
			var slide := smoothstep(0.47,0.98,transfer)
			var chip := chip_start.lerp(chip_end,slide)
			var above := chip + Vector3(0,0.056,0.135)
			above.y += 0.085 * sin(PI * smoothstep(0.07,0.47,transfer))
			above.y += 0.075 * sin(PI * smoothstep(0.98,1.48,transfer))
			# The fingertips, rather than the forearm center, lead the transfer.
			var desired := torso.to_local(to_global(above))
			var palm: Vector3 = arm["palm"]
			var rest_hand := rig.transform * palm
			# Hold the palm level on contact; ease back to the idle wrist afterwards.
			rig.rotation = rig.rotation.lerp(Vector3(-torso.rotation.x,0,0),reach)
			var offset := rig.basis * palm
			rig.position = rest_hand.lerp(desired,reach) - offset
			grip = lerpf(grip,0.82,reach)
			var rise := 0.004 * sin(PI*slide)
			transfer_chip.position = chip + Vector3(0,rise,0)
			transfer_chip.visible = transfer >= 0.44 and transfer < 1.12
		var digits: Array[Node3D] = arm["digits"]
		var tips: Array[Node3D] = arm["tips"]
		for digit in range(digits.size()):
			var bend := grip * (0.59 + digit * 0.065)
			digits[digit].rotation.x = -bend
			tips[digit].rotation.x = -bend * 0.76
			digits[digit].rotation.y = (digit-1.5) * (1.0-grip) * 0.08 if digit < 4 else side * (0.42 + grip*0.33)
		# Keep the wrist position independent of elbow lift. This gives a higher
		# approach over the rail without making fingers hover above the chip.
		var up_in_rig := rig.global_basis.inverse() * Vector3.UP
		var hand_gap := _hand_clearance(arm)
		if hand_gap < 0.012:
			hand.position += up_in_rig * (0.013-hand_gap)
		var fixed_hand := hand.global_transform
		for _pass in range(4):
			var gap := _elbow_clearance(side)
			if gap >= 0.008:
				break
			rig.position += torso.global_basis.inverse() * Vector3.UP * ((0.010-gap) * 1.9)
			hand.global_transform = fixed_hand
		var lower: MeshInstance3D = arm["lower"]
		var segment := hand.position
		lower.position = segment * 0.5
		lower.quaternion = Quaternion(Vector3.UP,segment.normalized())
		lower.scale.y = segment.length() / Vector3(arm["palm"]).length()
		var axis := rig.position - shoulder
		upper.position = (shoulder+rig.position)*0.5
		upper.quaternion = Quaternion(Vector3.UP,axis.normalized())
		upper.scale.y = axis.length() / rest.distance_to(shoulder)
		elbow_ball.position = rig.position

func arm_clearance(side: int) -> float:
	return minf(_hand_clearance(arms[side]),_elbow_clearance(side))

func _hand_clearance(arm: Dictionary) -> float:
	var hand: Node3D = arm["hand"]
	var gap := _table_gap(hand.to_global(Vector3(0,-0.006,-0.019)),0.047)
	gap = minf(gap,_table_gap(hand.global_position,0.047))
	for pivot: Node3D in arm["digits"]:
		gap = minf(gap,_table_gap(pivot.global_position,0.019))
	for tip: Node3D in arm["tips"]:
		gap = minf(gap,_table_gap(tip.to_global(Vector3(0,0,-0.012)),0.020))
	return gap

func _elbow_clearance(side: int) -> float:
	var rig: Node3D = left_forearm if side < 0 else right_forearm
	var arm: Dictionary = arms[side]
	var hand: Node3D = arm["hand"]
	var shoulder := torso.to_global(arm["shoulder"])
	var gap := 10.0
	for step in range(7):
		var mix := float(step)/6
		gap = minf(gap,_table_gap(rig.global_position.lerp(hand.global_position,mix),lerpf(0.084,0.047,mix)))
		gap = minf(gap,_table_gap(shoulder.lerp(rig.global_position,mix),lerpf(0.098,0.073,mix)))
	return gap

func _table_gap(point: Vector3, radius: float) -> float:
	# The extra radius makes these probes conservative near an elliptical edge.
	if Vector2(point.x/(2.62+radius),point.z/(1.345+radius)).length_squared() <= 1.0:
		return point.y - radius - 0.929
	if Vector2(point.x/(2.814+radius),point.z/(1.534+radius)).length_squared() <= 1.0:
		return point.y - radius - 0.895
	return 10.0

func _build_chair() -> void:
	chair = Node3D.new()
	chair.name = "PokerChair"
	add_child(chair)
	var cushion := Finish.apply(_material("#24222e", 0.91, 0.0),"cloth")
	var frame := _material("#383645", 0.43, 0.42)
	var plinth := _taper(chair,Vector3(0,0.15,0.13),0.21,0.25,0.29,frame)
	plinth.scale.z = 0.82
	_box(chair,Vector3(0,0.37,0.06),Vector3(0.64,0.12,0.59),frame)
	_oval(chair,Vector3(0,0.45,0.012),Vector3(0.33,0.075,0.30),cushion)
	var back := _box(chair,Vector3(0,0.68,0.31),Vector3(0.61,0.39,0.115),frame)
	back.rotation.x = 0.155
	_oval(chair,Vector3(0,0.70,0.24),Vector3(0.29,0.23,0.10),cushion)
	_box(chair,Vector3(0,0.59,0.379),Vector3(0.41,0.018,0.011),signal_ink)
	for side in [-1.0,1.0]:
		_segment(chair,Vector3(0.255*side,0.42,0.12),Vector3(0.305*side,0.65,-0.08),0.033,0.038,frame)
		_box(chair,Vector3(0.306*side,0.645,-0.045),Vector3(0.068,0.058,0.23),cushion)

func _build_body() -> void:
	var broad: float = WIDTHS[profile]
	pelvis = _oval(self,Vector3(0,0.57,-0.026),Vector3(0.228*broad,0.14,0.179),joint)
	body_skin = _mesh(torso,Chassis.torso(profile,broad),Vector3.ZERO,shell)
	body_skin.name = "FittedChassis"
	body_armor = _mesh(torso,Chassis.armor(profile,broad),Vector3.ZERO,inlay)
	body_armor.name = "ProfileArmor"
	_mesh(torso,Chassis.fasteners(profile),Vector3.ZERO,trim).name = "FastenerBatch"
	_mesh(torso,Chassis.edge_wear(profile,broad),Vector3.ZERO,wear_ink).name = "ContactWearBatch"
	_oval(torso,Vector3(0,0.523,-0.008),Vector3(0.133,0.072,0.118),joint)
	_taper(torso,Vector3(0,0.588,-0.017),0.073,0.083,0.17,inlay)
	for y in [0.55,0.586,0.62]:
		_taper(torso,Vector3(0,y,-0.017),0.082,0.082,0.015,joint)
	for side in [-1.0,1.0]:
		var hip := Vector3(0.13*side,0.55,-0.07)
		var knee := Vector3(0.203*side,0.47,-0.39)
		var ankle := Vector3(0.211*side,0.14,-0.345)
		var boot := Vector3(0.219*side,0.075,-0.400)
		var leg_width: float = [1.0,0.89,0.92,0.97][profile]
		legs[int(side)] = {"hip":hip, "knee":knee, "ankle":ankle, "boot":boot,
			"thigh":_fitted_limb(self,hip,knee,0.109*leg_width,0.094*leg_width,side,shell),
			"cap":_oval(self,knee,Vector3(0.094*leg_width,0.098,0.100),inlay),
			"shin":_fitted_limb(self,knee,ankle,0.087*leg_width,0.058*leg_width,side,trim),
			"foot":_mesh(self,Chassis.boot(profile,side),boot,shell)}
		var shoulder := Vector3(0.224*broad*side,0.396,0.005)
		var elbow := Vector3(0.310*side,0.205,-0.138)
		var wrist := Vector3(0.222*side,0.291,-0.438)
		var upper := _fitted_limb(torso,shoulder,elbow,0.093,0.066,side,shell)
		var elbow_ball := _oval(torso,elbow,Vector3(0.073,0.072,0.068),joint)
		var palm_rig := Node3D.new()
		torso.add_child(palm_rig)
		palm_rig.position = elbow
		if side < 0:
			left_forearm = palm_rig
		else:
			right_forearm = palm_rig
		var palm := wrist - elbow
		var lower := _fitted_limb(palm_rig,Vector3.ZERO,palm,0.079,0.043,side,inlay)
		var arm := _build_hand(palm_rig,palm,int(side))
		arm.merge({"upper":upper,"lower":lower,"elbow_ball":elbow_ball,"shoulder":shoulder,"elbow":elbow})
		arms[int(side)] = arm
		var pauldron := _mesh(torso,Chassis.shoulder(profile,side),shoulder+Vector3(0.021*side,0.039,0.017),inlay)
		pauldron.name = "FittedPauldron"
		pauldron.rotation.y = side*([0.02,0.17,0.22,0.09][profile] as float)
		_segment(torso,Vector3(0.095*side,0.457,0.117),Vector3(0.117*side,0.23,0.145),0.010,0.010,signal_ink)
		_segment(torso,Vector3(0.069*side,0.345,-0.185),Vector3(0.167*side,0.435,-0.113),0.009,0.012,signal_ink)

func _build_helmet() -> void:
	match profile:
		0: # Atlas: blunt weld-mask, twin orange eye slits and heavy jaw pads.
			_oval(helmet,Vector3.ZERO,Vector3(0.156,0.169,0.145),shell)
			_plate(helmet,Vector3(0,-0.020,-0.092),Vector3(0.215,0.218,0.126),0.024,inlay)
			_box(helmet,Vector3(0,0.035,-0.161),Vector3(0.222,0.048,0.015),visor)
			for side in [-1.0,1.0]:
				_box(helmet,Vector3(side*0.059,0.036,-0.171),Vector3(0.088,0.016,0.009),signal_ink)
				_box(helmet,Vector3(side*0.126,-0.072,-0.057),Vector3(0.073,0.112,0.090),joint)
		1: # Vega: swept helmet shell, full wrap visor and split fin behind the temples.
			_oval(helmet,Vector3(0,0.011,0.017),Vector3(0.128,0.169,0.167),shell)
			_oval(helmet,Vector3(0,0.023,-0.055),Vector3(0.130,0.051,0.112),visor)
			_segment(helmet,Vector3(-0.097,0.024,-0.130),Vector3(0.097,0.024,-0.130),0.011,0.011,signal_ink)
			for side in [-1.0,1.0]:
				_segment(helmet,Vector3(0.099*side,0.028,0.078),Vector3(0.081*side,0.127,0.191),0.025,0.012,inlay)
				_oval(helmet,Vector3(0.125*side,0.02,0.031),Vector3(0.025,0.043,0.061),signal_ink)
		2: # Nova: tall hood, deep black faceplate and two sloped cheek traces.
			_mesh(helmet,Machined.hood(),Vector3.ZERO,shell)
			_oval(helmet,Vector3(0,-0.009,-0.080),Vector3(0.116,0.146,0.101),visor)
			for side in [-1.0,1.0]:
				_segment(helmet,Vector3(0.060*side,-0.089,-0.151),Vector3(0.117*side,0.071,-0.079),0.010,0.012,signal_ink)
				_segment(helmet,Vector3(0.080*side,0.121,0.120),Vector3(0.031*side,0.214,0.037),0.018,0.023,inlay)
			_box(helmet,Vector3(0,0.030,-0.184),Vector3(0.076,0.016,0.007),signal_ink)
		3: # Echo: double temple receivers and an offset stacked blue display.
			_oval(helmet,Vector3.ZERO,Vector3(0.137,0.169,0.139),shell)
			_oval(helmet,Vector3(0,0.012,-0.087),Vector3(0.114,0.114,0.078),visor)
			for side in [-1.0,1.0]:
				_oval(helmet,Vector3(0.132*side,0.029,0.024),Vector3(0.039,0.063,0.067),inlay)
				_segment(helmet,Vector3(0.129*side,0.062,0.035),Vector3(0.121*side,0.220,0.074),0.027,0.012,shell)
				_oval(helmet,Vector3(0.123*side,0.211,0.071),Vector3(0.014,0.026,0.021),signal_ink)
			for bar in range(3):
				_box(helmet,Vector3(0.029,0.057-bar*0.034,-0.158),Vector3(0.122-bar*0.025,0.011,0.017),signal_ink)
	# Rear views convey each agent's identity too.
	for k in range(profile+1):
		_box(helmet,Vector3(-0.038+0.024*k,0.009,0.151),Vector3(0.014,0.033,0.023),signal_ink)

func _build_signature() -> void:
	match profile:
		0:
			# Raised weld-mask bolts and a vented industrial respirator.
			for x in [-0.087,0.087]:
				for y in [-0.09,0.093]:
					_oval(helmet,Vector3(x,y,-0.156),Vector3(0.010,0.010,0.010),signal_ink)
			for line in range(4):
				_box(helmet,Vector3(-0.054+line*0.036,-0.066,-0.157),Vector3(0.013,0.047,0.014),joint)
		1:
			# Optical index on the temple and parallel signal tracks.
			for side in [-1.0,1.0]:
				for track in range(3):
					var y := 0.044 + track * 0.026
					_segment(helmet,Vector3(0.105*side,y,0.047),Vector3(0.073*side,y+0.05,0.125),0.004,0.005,signal_ink)
			_oval(helmet,Vector3(0,0.016,-0.167),Vector3(0.024,0.024,0.009),inlay)
		2:
			# The hood carries three little luminous knots and a collar talisman.
			for side in [-1.0,1.0]:
				for stud in range(3):
					_oval(helmet,Vector3(side*(0.118-stud*0.012),0.097+stud*0.039,-0.026),
						Vector3(0.008,0.011,0.012),signal_ink)
			_segment(torso,Vector3(0,0.48,-0.157),Vector3(0,0.365,-0.191),0.005,0.006,signal_ink)
			var pendant := _box(torso,Vector3(0,0.366,-0.192),Vector3(0.033,0.033,0.008),signal_ink)
			pendant.rotation.z = PI * 0.25
		3:
			# Asymmetric duplex aerial, mic boom and a lit wrist terminal.
			_segment(helmet,Vector3(-0.135,0.036,-0.012),Vector3(-0.052,-0.072,-0.17),0.009,0.007,inlay)
			_oval(helmet,Vector3(-0.052,-0.072,-0.171),Vector3(0.020,0.012,0.010),signal_ink)
			_box(right_forearm,Vector3(-0.077,0.126,-0.221),Vector3(0.088,0.024,0.095),visor)
			for tick in range(3):
				_box(right_forearm,Vector3(-0.10+tick*0.022,0.141,-0.223),Vector3(0.008,0.008,0.047),signal_ink)

func _build_hardware() -> void:
	# Pieces follow their existing head/torso rigs. Do not grow the arm envelope.
	var sternum := _plate(torso,Vector3(0,0.388,-0.174),Vector3(0.31*WIDTHS[profile],0.125,0.029),0.010,gasket)
	sternum.rotation.x = -0.08
	for side in [-1.0,1.0]:
		var blade := _plate(torso,Vector3(side*0.125,0.388,-0.191),Vector3(0.062,0.109,0.028),0.008,trim)
		blade.rotation.z = -side*0.24
		_segment(torso,Vector3(side*0.057,0.444,-0.194),Vector3(side*0.081,0.256,-0.173),0.011,0.015,joint)
		# Recessed gaskets and satin fastening heads are readable in 1080p portraits.
		for y in [0.33,0.428]:
			_oval(torso,Vector3(side*0.139,y,-0.207),Vector3(0.011,0.009,0.004),inlay)
	var serial := _plate(torso,Vector3(0,0.389,-0.204),Vector3(0.124,0.039,0.013),0.005,trim)
	serial.rotation.x = -0.08
	for i in range(profile+1):
		_box(torso,Vector3(-0.027+i*0.018,0.389,-0.214),Vector3(0.010,0.013,0.004),signal_ink)
	var seal_offsets := [0.12,0.128,0.119,0.13]
	for side in [-1.0,1.0]:
		var x: float = seal_offsets[profile]*side
		var y := 0.008
		_oval(helmet,Vector3(x,y,-0.055),Vector3(0.038,0.066,0.062),gasket)
		var earpiece := _plate(helmet,Vector3(x*1.20,y,-0.03),Vector3(0.041,0.081,0.089),0.012,trim)
		earpiece.rotation.z = side*0.12
		match profile:
			0:
				var cheek := _plate(helmet,Vector3(0.075*side,-0.101,-0.160),Vector3(0.067,0.058,0.023),0.008,trim)
				cheek.rotation.z = side*0.20
				for i in range(3):
					_box(helmet,Vector3(side*(0.028+0.019*i),-0.046,-0.178),Vector3(0.010,0.019,0.008),gasket)
			1:
				_segment(helmet,Vector3(side*0.075,0.065,-0.126),Vector3(side*0.13,0.073,0.079),0.011,0.015,trim)
				_segment(helmet,Vector3(side*0.067,0.086,0.04),Vector3(side*0.071,0.145,0.171),0.009,0.016,trim)
			2:
				_segment(helmet,Vector3(side*0.124,0.073,-0.068),Vector3(side*0.085,-0.113,-0.142),0.014,0.012,trim)
				_oval(helmet,Vector3(0.047*side,0.021,-0.177),Vector3(0.026,0.026,0.011),gasket)
				_oval(helmet,Vector3(0.047*side,0.022,-0.190),Vector3(0.014,0.009,0.007),signal_ink)
			3:
				for i in range(3):
					_box(helmet,Vector3(side*0.158,-0.012+i*0.020,-0.079),Vector3(0.012,0.007,0.024),gasket)
				_oval(helmet,Vector3(side*0.169,0.064,0.015),Vector3(0.012,0.026,0.038),trim)

func _plate(parent: Node3D, at: Vector3, size: Vector3, edge: float, material: Material) -> MeshInstance3D:
	return _mesh(parent,Machined.chamfered(size,edge),at,material)

func _build_silhouette() -> void:
	# All additions are above the shoulders, on existing rigs, outside arm probes.
	match profile:
		0: # Atlas: squared foundry crown and broad, stepped shoulder caps.
			var crown := _mesh(helmet,Chassis.shoulder(0,1),Vector3(0,0.102,0.029),shell)
			crown.scale = Vector3(1.04,1.36,0.98)
			crown.rotation.x = -0.09
			_plate(helmet,Vector3(0,0.075,-0.145),Vector3(0.256,0.069,0.066),0.014,trim)
			for side in [-1.0,1.0]:
				var saddle := _plate(torso,Vector3(side*0.270,0.475,0.012),Vector3(0.161,0.032,0.212),0.010,trim)
				saddle.rotation.z = -side*0.23
				for vent in range(3):
					_box(helmet,Vector3(side*0.148,0.045+vent*0.029,0.03),Vector3(0.008,0.010,0.112),gasket)
		1: # Vega: swept crest and low, tapered flight shoulders.
			for side in [-1.0,1.0]:
				var fin := _plate(helmet,Vector3(side*0.073,0.116,0.129),Vector3(0.032,0.120,0.216),0.012,shell)
				fin.rotation.x = -0.40
				var cap := _plate(torso,Vector3(side*0.248,0.464,0.037),Vector3(0.086,0.024,0.241),0.009,trim)
				cap.rotation.y = side*0.24
				_segment(helmet,Vector3(side*0.115,0.087,-0.113),Vector3(side*0.118,0.076,0.11),0.017,0.021,gasket)
		2: # Nova: peaked hood, recessed face and high segmented mantle.
			for side in [-1.0,1.0]:
				var mantle := _plate(torso,Vector3(side*0.197,0.491,0.042),Vector3(0.122,0.054,0.188),0.020,trim)
				mantle.rotation.z = -side*0.48
				_segment(helmet,Vector3(side*0.124,0.084,-0.11),Vector3(side*0.088,-0.104,-0.16),0.019,0.015,gasket)
		3: # Echo: circular receiver housings and asymmetric communications pack.
			for side in [-1.0,1.0]:
				_oval(helmet,Vector3(side*0.163,0.032,0.026),Vector3(0.049,0.094,0.094),shell)
				_oval(helmet,Vector3(side*0.201,0.032,0.026),Vector3(0.016,0.063,0.063),trim)
			_plate(torso,Vector3(-0.23,0.49,0.105),Vector3(0.152,0.196,0.171),0.023,shell)
			_plate(torso,Vector3(0.25,0.434,0.022),Vector3(0.164,0.073,0.21),0.021,trim)
	# Broken satin edges at frequent contact points; never luminous wear.
	for side in [-1.0,1.0]:
		for nick in range(3):
			_box(helmet,Vector3(side*(0.057+nick*0.014),-0.105,-0.158),Vector3(0.009,0.003,0.003),trim)
		_plate(torso,Vector3(side*0.13,0.29,0.133),Vector3(0.041,0.006,0.008),0.002,trim)

func _material(hex: String, rough: float, metal: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = rough
	material.metallic = metal
	return material

func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	if material == signal_ink:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	instance.position = at
	return instance

func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,mesh,at,material)

func _oval(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var instance := _mesh(parent,mesh,at,material)
	instance.scale = size
	return instance

func _taper(parent: Node3D, at: Vector3, top: float, bottom: float, span: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = span
	mesh.radial_segments = 12
	mesh.rings = 1
	return _mesh(parent,mesh,at,material)

func _segment(parent: Node3D, start: Vector3, finish: Vector3, near_width: float, far_width: float, material: Material) -> MeshInstance3D:
	var axis := finish - start
	var instance := _taper(parent,(start+finish)*0.5,far_width,near_width,axis.length(),material)
	instance.quaternion = Quaternion(Vector3.UP,axis.normalized())
	return instance

func _fitted_limb(parent: Node3D, a: Vector3, b: Vector3, near: float, far: float, side: float, material: Material) -> MeshInstance3D:
	var axis := b-a
	var span := axis.length()
	var casing := _mesh(parent,Chassis.limb(span,near,far,profile,side),(a+b)*0.5,material)
	casing.quaternion = Quaternion(Vector3.UP,axis.normalized())
	casing.set_meta("rest_span",span)
	return casing
