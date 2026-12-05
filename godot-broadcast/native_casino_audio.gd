extends Node3D
## Original, synthesized spatial sound; no model prompts, external media or music.
const RATE := 22050
const FootstepClock = preload("res://footstep_clock.gd")
var step_clock := FootstepClock.new()
var step_player: AudioStreamPlayer3D
var step_samples: Array[AudioStreamWAV] = []
var audit_steps := false
const GAMES := ["blackjack","baccarat","slots","roulette","craps","sic_bo","liars_dice"]
const STREETS := ["pre-flop","flop","turn","river"]
var sources: Array[AudioStreamPlayer3D] = []
var cue: AudioStreamPlayer3D
var cue_streams: Dictionary = {}
var anchors: Dictionary = {}
var epoch := ""
var hand := -1
var phase := ""
var side_key := ""
var side_seq := -1
var primed := false

static func synth(kind: String) -> AudioStreamWAV:
	var loop := kind == "air" or kind == "motor"
	var seconds := 2.0 if loop else (0.24 if kind == "dice" else 0.14)
	var count := roundi(seconds*RATE)
	var pcm := PackedByteArray()
	pcm.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 92742 if kind == "step_right" else 92741
	for i in range(count):
		var t := float(i)/RATE
		var value := 0.0
		if loop:
			# Integer cycles over the complete 2-second loop avoid a seam.
			var pitch := 55.0 if kind == "motor" else 73.0
			value = (sin(TAU*pitch*t)*0.055 + sin(TAU*pitch*2.0*t)*0.016) * (0.84+0.16*cos(TAU*0.5*t))
		else:
			var attack := minf(1.0,t/0.004)
			var envelope := attack*pow(maxf(0.0,1.0-t/seconds),3.0)
			var noise := rng.randf_range(-1.0,1.0)
			if kind == "dice":
				var pulse := 0.55+0.45*cos(TAU*19.0*t)
				value = (noise*0.16+sin(TAU*420.0*t)*0.05)*envelope*pulse
			elif kind in ["step_left","step_right"]:
				var heel := sin(TAU*85.0*t)*0.18*exp(-t*38.0)
				var sole := noise*0.12*exp(-t*65.0)
				var casing := sin(TAU*510.0*t)*0.024*exp(-t*75.0)
				value = attack*(heel+sole+casing)*maxf(0.0,1.0-t/seconds)
			elif kind == "machine":
				value = (sin(TAU*660.0*t)+0.45*sin(TAU*990.0*t))*0.09*envelope
			else:
				value = (noise*0.10+sin(TAU*880.0*t)*0.025)*envelope
		pcm.encode_s16(i*2,clampi(roundi(value*32767),-32767,32767))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = RATE
	sample.stereo = false
	sample.data = pcm
	if loop:
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sample.loop_begin = 0
		sample.loop_end = count
	return sample

func setup(game_anchors: Dictionary) -> void:
	audit_steps = "--audit-feed" in OS.get_cmdline_user_args()
	anchors = game_anchors.duplicate()
	var air := synth("air")
	var motor := synth("motor")
	for spec in [[Vector3(-3.82,1.0,-2.54),air],[Vector3(5.45,1.1,16.5),air],[Vector3(-6.0,1.1,10.4),motor]]:
		var player := AudioStreamPlayer3D.new()
		player.position = spec[0]
		player.stream = spec[1]
		player.unit_size = 2.0
		player.max_distance = 7.0
		player.volume_db = -19.0
		player.max_db = -12.0
		add_child(player)
		sources.append(player)
		player.play()
	for kind in ["card","dice","machine"]:
		cue_streams[kind] = synth(kind)
	cue = AudioStreamPlayer3D.new()
	cue.unit_size = 2.0
	cue.max_distance = 8.0
	cue.volume_db = -10.0
	cue.max_db = -8.0
	add_child(cue)
	step_samples = [synth("step_left"),synth("step_right")]
	step_player = AudioStreamPlayer3D.new()
	step_player.unit_size = 2.0
	step_player.max_distance = 8.0
	step_player.volume_db = -13.0
	step_player.max_db = -10.0
	add_child(step_player)

func walk_idle() -> void:
	step_clock.disarm()
	if step_player != null and step_player.playing:
		step_player.stop()

func walk_step(key: String, distance: float, moving: float, walker: Node3D, now: int) -> void:
	var side := step_clock.contact(key,distance,moving,now)
	if side == 0 or step_player == null:
		return
	var contact_position: Vector3 = walker.call("boot_world_position",side)
	step_player.position = to_local(contact_position)
	step_player.stream = step_samples[0 if side < 0 else 1]
	step_player.play()
	if audit_steps:
		print("FOLEY STEP %s %d" % [walker.name,side])

func reset() -> void:
	primed = false
	epoch = ""
	hand = -1
	phase = ""
	side_key = ""
	side_seq = -1

func _whole(raw: Variant) -> int:
	if not (raw is int or raw is float) or not is_finite(float(raw)) or raw < 0 or raw > 9007199254740991 or floor(float(raw)) != raw:
		return -1
	return int(raw)

func transition(snapshot: Dictionary, fresh: bool, side: String) -> Dictionary:
	var session: Variant = snapshot.get("spectator_session")
	var number := _whole(snapshot.get("hand_number"))
	if not fresh or not session is String or session.is_empty() or number < 1:
		# Disarm playback, but retain high-water marks until a valid new
		# hand/session arrives. A brief outage must not replay an old cue.
		primed = false
		return {}
	if epoch == session and number < hand:
		return {}
	var same_hand: bool = epoch == session and number == hand
	if not same_hand:
		phase = ""
		side_key = ""
		side_seq = -1
	var current_phase := str(snapshot.get("stage","")).to_lower()
	var old_rank := 4 if phase == "showdown" else STREETS.find(phase)
	var rank := 4 if current_phase == "showdown" else STREETS.find(current_phase)
	var raw: Variant = snapshot.get("side_table")
	var game := ""
	var seq := -1
	var note := ""
	if raw is Dictionary and current_phase == "showdown" and snapshot.get("next_to_act") == null:
		var proposed := str(raw.get("game",""))
		if proposed in GAMES and side == "side_"+proposed and _whole(raw.get("hand")) == number and _whole(raw.get("seat")) in [0,1,2,3]:
			game = proposed
			seq = _whole(raw.get("seq"))
			note = str(raw.get("note",""))
	var result := {}
	if primed and same_hand:
		if game.is_empty() and current_phase in STREETS and rank == old_rank+1:
			result = {"kind":"card","game":"holdem"}
		elif not game.is_empty() and seq > 0 and ((game == side_key and seq == side_seq+1) or (side_key.is_empty() and seq == 1)):
			if game in ["craps","sic_bo","liars_dice"] and note in ["roll","reveal","called"]:
				result = {"kind":"dice","game":game}
			elif game in ["slots","roulette"] and note in ["spin","reel_stop"]:
				result = {"kind":"machine","game":game}
			elif game in ["blackjack","baccarat"] and note in ["left_card","right_card"]:
				result = {"kind":"card","game":game}
	epoch = session
	hand = number
	# Only advance within a hand. A masked side shot, duplicate/older
	# HTTP snapshot or obsolete beat must not rewind the cue cursor.
	if rank >= old_rank and rank >= 0:
		phase = current_phase
	if not game.is_empty() and seq > 0 and (side_key.is_empty() or game == side_key) and seq > side_seq:
		side_key = game
		side_seq = seq
	primed = true
	return result

func observe(snapshot: Dictionary, fresh: bool, side: String) -> void:
	var event := transition(snapshot,fresh,side)
	if not fresh:
		if cue.playing:
			cue.stop()
		return
	if event.is_empty() or not anchors.has(event["game"]):
		return
	cue.stop()
	cue.position = anchors[event["game"]] + Vector3(0,1.0,0)
	cue.stream = cue_streams[event["kind"]]
	cue.play()

static func smoke() -> void:
	FootstepClock.smoke()
	assert(synth("step_left").data.size() == roundi(0.14*RATE)*2)
	assert(synth("step_left").data != synth("step_right").data)
	var unit = load("res://native_casino_audio.gd").new()
	var sample := {"spectator_session":"fixture","hand_number":1,"stage":"Pre-Flop","next_to_act":0}
	assert(unit.transition(sample,true,"").is_empty())
	sample["stage"] = "Flop"
	assert(unit.transition(sample,true,"") == {"kind":"card","game":"holdem"})
	assert(unit.transition(sample,true,"").is_empty())
	sample["stage"] = "Showdown"
	sample["next_to_act"] = null
	sample["side_table"] = {"hand":1,"seat":0,"game":"slots","seq":1,"note":"spin"}
	assert(unit.transition(sample,true,"side_slots") == {"kind":"machine","game":"slots"})
	assert(unit.transition(sample,true,"side_slots").is_empty())
	assert(unit.transition(sample,false,"").is_empty())
	assert(unit.transition(sample,true,"side_slots").is_empty())
	sample["side_table"]["seq"] = 3
	sample["side_table"]["note"] = "reel_stop"
	assert(unit.transition(sample,true,"side_slots").is_empty())
	# Out-of-order frames, temporary camera suppression and a feed outage
	# must not cause old machine sounds to replay.
	sample["side_table"]["seq"] = 2
	assert(unit.transition(sample,true,"side_slots").is_empty())
	sample["side_table"]["seq"] = 3
	assert(unit.transition(sample,true,"side_slots").is_empty())
	assert(unit.transition(sample,true,"").is_empty())
	sample["side_table"]["seq"] = 1
	sample["side_table"]["note"] = "spin"
	assert(unit.transition(sample,true,"side_slots").is_empty())
	sample["side_table"]["seq"] = 4
	sample["side_table"]["note"] = "reel_stop"
	assert(unit.transition(sample,true,"side_slots") == {"kind":"machine","game":"slots"})
	sample["stage"] = "Flop"
	assert(unit.transition(sample,true,"").is_empty())
	sample["stage"] = "Turn"
	assert(unit.transition(sample,true,"").is_empty())
	assert(unit.transition(sample,false,"").is_empty())
	sample["stage"] = "Showdown"
	assert(unit.transition(sample,true,"").is_empty())
	sample["side_table"]["seq"] = 1
	assert(unit.transition(sample,true,"side_slots").is_empty())
	sample["spectator_session"] = "restart"
	assert(unit.transition(sample,true,"side_slots").is_empty())
	sample["hand_number"] = 2
	sample["stage"] = "Pre-Flop"
	sample["next_to_act"] = 0
	assert(unit.transition(sample,true,"").is_empty())
	sample["stage"] = "Flop"
	assert(unit.transition(sample,true,"") == {"kind":"card","game":"holdem"})
	sample["hand_number"] = 1
	assert(unit.transition(sample,true,"").is_empty())
	sample["hand_number"] = 2
	sample["stage"] = "Turn"
	assert(unit.transition(sample,true,"") == {"kind":"card","game":"holdem"})
	var loop := synth("air")
	assert(loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.data.size() == RATE*4)
	assert(synth("card").data.size() == roundi(0.14*RATE)*2)
	unit.free()
	print("NATIVE AUDIO SMOKE PASS: original PCM, deduplication, gap and reconnect suppression")
