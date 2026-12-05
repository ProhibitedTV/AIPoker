extends Node3D
## Original, synthesized spatial sound; no model prompts, external media or music.
const RATE := 22050
const FootstepClock = preload("res://footstep_clock.gd")
var step_clock := FootstepClock.new()
var step_player: AudioStreamPlayer3D
var step_samples: Array[AudioStreamWAV] = []
var audit_steps := false
var bed_player: AudioStreamPlayer
var action_player: AudioStreamPlayer
var action_streams: Dictionary = {}
var action_epoch := ""
var action_hand := -1
var action_sequence := -1
const BED_SECONDS := 16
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
	var seconds := 2.0 if loop else (0.24 if kind in ["dice","chips"] else 0.14)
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
			elif kind == "chips":
				for delay: float in [0.0,0.036,0.089]:
					var age := t-delay
					if age >= 0.0:
						value += minf(age/0.002,1.0)*exp(-age*65.0)*(noise*0.22+sin(TAU*1430.0*age)*0.15+sin(TAU*2360.0*age)*0.07)
				value *= maxf(0.0,1.0-t/seconds)
			elif kind == "check":
				value = attack*(sin(TAU*225.0*t)*0.27+noise*0.13)*exp(-t*48.0)
			elif kind == "fold":
				value = attack*(noise*0.19+sin(TAU*340.0*t)*0.04)*envelope
			elif kind == "machine":
				value = (sin(TAU*660.0*t)+0.45*sin(TAU*990.0*t))*0.09*envelope
			else:
				value = (noise*0.23+sin(TAU*880.0*t)*0.055)*envelope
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

static func synth_bed() -> AudioStreamWAV:
	# All oscillators complete integer cycles over the loop. Generate once.
	var count := RATE*BED_SECONDS
	var pcm := PackedByteArray()
	pcm.resize(count*4)
	for i in range(count):
		var p := TAU*float(i)/float(count)
		var swell := 0.79+0.21*cos(p)
		var bass := sin(p*1175.0)*0.095 + sin(p*587.0)*0.045
		var d := sin(p*2349.0+0.28*sin(p))*0.065
		var f := sin(p*2794.0+0.23*sin(p*2.0))*0.045
		var fifth := sin(p*3520.0+0.32*cos(p))*0.038
		var texture := (sin(p*8191.0)*0.009+sin(p*10133.0)*0.006)*(0.7+0.3*cos(p*3.0))
		var left := bass+swell*(d+f+fifth)+texture+sin(p*4700.0)*0.016
		var right := bass+swell*(d+f+fifth)+texture+sin(p*4701.0+0.5)*0.016
		pcm.encode_s16(i*4,clampi(roundi(left*32767.0),-32767,32767))
		pcm.encode_s16(i*4+2,clampi(roundi(right*32767.0),-32767,32767))
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = RATE
	sample.stereo = true
	sample.data = pcm
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_begin = 0
	sample.loop_end = count
	return sample

func setup(game_anchors: Dictionary) -> void:
	audit_steps = "--audit-feed" in OS.get_cmdline_user_args()
	anchors = game_anchors.duplicate()
	bed_player = AudioStreamPlayer.new()
	bed_player.stream = synth_bed()
	bed_player.volume_db = -2.0
	add_child(bed_player)
	bed_player.play()
	action_player = AudioStreamPlayer.new()
	action_player.volume_db = -4.0
	add_child(action_player)
	for kind in ["chips","check","fold"]:
		action_streams[kind] = synth(kind)
	print("RAINLINE AUDIO: stereo atmosphere, action Foley and spatial cues active")
	var air := synth("air")
	var motor := synth("motor")
	for spec in [[Vector3(-3.82,1.0,-2.54),air],[Vector3(5.45,1.1,16.5),air],[Vector3(-6.0,1.1,10.4),motor]]:
		var player := AudioStreamPlayer3D.new()
		player.position = spec[0]
		player.stream = spec[1]
		player.unit_size = 2.0
		player.max_distance = 7.0
		player.volume_db = -14.0
		player.max_db = -12.0
		add_child(player)
		sources.append(player)
		player.play()
	for kind in ["card","dice","machine"]:
		cue_streams[kind] = synth(kind)
	cue = AudioStreamPlayer3D.new()
	cue.unit_size = 2.0
	cue.max_distance = 12.0
	cue.volume_db = -5.0
	cue.max_db = -5.0
	add_child(cue)
	step_samples = [synth("step_left"),synth("step_right")]
	step_player = AudioStreamPlayer3D.new()
	step_player.unit_size = 2.0
	step_player.max_distance = 8.0
	step_player.volume_db = -8.0
	step_player.max_db = -8.0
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

func action_transition(snapshot: Dictionary, verb: String, seat: int) -> String:
	var session: Variant = snapshot.get("spectator_session")
	var number := _whole(snapshot.get("hand_number"))
	var seq := _whole(snapshot.get("event_sequence"))
	if not session is String or session.is_empty() or number < 1 or seq < 0:
		return ""
	var same: bool = session == action_epoch and number == action_hand
	if session == action_epoch and (number < action_hand or (same and seq <= action_sequence)):
		return ""
	action_epoch = session
	action_hand = number
	action_sequence = seq
	if not same or seat not in [0,1,2,3] or str(snapshot.get("stage","")).to_lower() not in STREETS:
		return ""
	if verb in ["call","bet","raise","all_in","small_blind","big_blind"]:
		return "chips"
	return verb if verb in ["check","fold"] else ""

func observe_action(snapshot: Dictionary, verb: String, seat: int) -> void:
	var kind := action_transition(snapshot,verb,seat)
	if kind.is_empty() or action_player == null:
		return
	action_player.stream = action_streams[kind]
	action_player.play()
	if audit_steps:
		print("FOLEY ACTION %s %d" % [kind,seat])

func reset() -> void:
	action_epoch = ""
	action_hand = -1
	action_sequence = -1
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
		if action_player != null and action_player.playing:
			action_player.stop()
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
	var bed := synth_bed()
	assert(bed.stereo and bed.loop_mode == AudioStreamWAV.LOOP_FORWARD and bed.data.size() == RATE*BED_SECONDS*4)
	var pcm := bed.data
	var sum_sq := 0.0
	var peak := 0.0
	var count := 0
	for i in range(0,pcm.size(),32):
		var value := float(pcm.decode_s16(i))/32767.0
		sum_sq += value*value
		peak = maxf(peak,absf(value))
		count += 1
	var rms := sqrt(sum_sq/float(count))
	assert(rms > 0.06 and rms < 0.20 and peak < 0.5)
	assert(absf(float(pcm.decode_s16(0)-pcm.decode_s16(pcm.size()-4))) < 2000.0)
	assert(absf(float(pcm.decode_s16(2)-pcm.decode_s16(pcm.size()-2))) < 2000.0)
	var action := {"spectator_session":"actions","hand_number":1,"stage":"Pre-Flop","event_sequence":1}
	assert(unit.action_transition(action,"raise",0).is_empty())
	action["event_sequence"] = 2
	assert(unit.action_transition(action,"raise",0) == "chips")
	assert(unit.action_transition(action,"raise",0).is_empty())
	action["event_sequence"] = 1
	assert(unit.action_transition(action,"fold",1).is_empty())
	action["event_sequence"] = 3
	assert(unit.action_transition(action,"check",1) == "check")
	action["event_sequence"] = 4
	assert(unit.action_transition(action,"fold",2) == "fold")
	action["event_sequence"] = 5
	action["stage"] = "Showdown"
	assert(unit.action_transition(action,"raise",0).is_empty())
	assert(synth("chips").data.size() == roundi(0.24*RATE)*2)
	print("AUDIO MIX SMOKE PASS: stereo bed RMS %.3f peak %.3f, bounded action cues" % [rms,peak])
	unit.free()
	print("NATIVE AUDIO SMOKE PASS: original PCM, deduplication, gap and reconnect suppression")
