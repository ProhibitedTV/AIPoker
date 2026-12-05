extends Node3D
## Offline mastered and reviewed audio assets. No runtime synthesis or fallback tones.
const FootstepClock = preload("res://footstep_clock.gd")
const CastVoice = preload("res://cast_voice.gd")
var cast_voice: Node
const MUSIC_DB := -9.0
const DUCK_DB := -18.0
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
var music_player: AudioStreamPlayer
var bank: Dictionary = {}
const ASSET_IDS := ["bed","music","air","motor","card","dice","machine","step_left","step_right","chips","check","fold"]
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

static func load_bank(directory: String) -> Dictionary:
	var result := {}
	var manifest_path := directory.path_join("bank.json")
	if not FileAccess.file_exists(manifest_path):
		return result
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not manifest is Dictionary or manifest.get("schema") != 1 or manifest.get("reviewed") != true or manifest.get("rights_checked") != true:
		return result
	var entries: Variant = manifest.get("assets")
	if not entries is Dictionary:
		return result
	for ident in ASSET_IDS:
		var record: Variant = entries.get(ident)
		var path := directory.path_join(ident+".wav")
		if not record is Dictionary or not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path,FileAccess.READ)
		if file == null or file.get_length() > 64*1024*1024:
			continue
		file.close()
		if record.get("sha256") != FileAccess.get_sha256(path):
			continue
		var sample := AudioStreamWAV.load_from_file(path)
		if sample == null or sample.format != AudioStreamWAV.FORMAT_16_BITS or sample.mix_rate != 48000:
			continue
		if ident in ["bed","music","air","motor"]:
			sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
			sample.loop_begin = 0
			sample.loop_end = int(sample.data.size() / float(4 if sample.stereo else 2))
		else:
			sample.loop_mode = AudioStreamWAV.LOOP_DISABLED
		result[ident] = sample
	return result

func setup(game_anchors: Dictionary) -> void:
	audit_steps = "--audit-feed" in OS.get_cmdline_user_args()
	anchors = game_anchors.duplicate()
	bed_player = AudioStreamPlayer.new()
	var directory := OS.get_environment("RAINLINE_AUDIO_DIR")
	if directory.is_empty():
		directory = ProjectSettings.globalize_path("res://audio-local")
	bank = load_bank(directory)
	bed_player.stream = bank.get("bed")
	bed_player.volume_db = -5.0
	add_child(bed_player)
	if bed_player.stream != null:
		bed_player.play()
	music_player = AudioStreamPlayer.new()
	music_player.stream = bank.get("music")
	music_player.volume_db = MUSIC_DB
	add_child(music_player)
	if music_player.stream != null:
		music_player.play()
	cast_voice = CastVoice.new()
	add_child(cast_voice)
	cast_voice.setup()
	action_player = AudioStreamPlayer.new()
	action_player.volume_db = -4.0
	add_child(action_player)
	for kind in ["chips","check","fold"]:
		action_streams[kind] = bank.get(kind)
	print("RAINLINE AUDIO: %d/%d reviewed assets loaded; missing assets remain silent" % [bank.size(),ASSET_IDS.size()])
	var air: AudioStreamWAV = bank.get("air")
	var motor: AudioStreamWAV = bank.get("motor")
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
		if player.stream != null:
			player.play()
	for kind in ["card","dice","machine"]:
		cue_streams[kind] = bank.get(kind)
	cue = AudioStreamPlayer3D.new()
	cue.unit_size = 2.0
	cue.max_distance = 12.0
	cue.volume_db = -5.0
	cue.max_db = -5.0
	add_child(cue)
	step_samples.assign([bank.get("step_left"),bank.get("step_right")])
	step_player = AudioStreamPlayer3D.new()
	step_player.unit_size = 2.0
	step_player.max_distance = 8.0
	step_player.volume_db = -8.0
	step_player.max_db = -8.0
	add_child(step_player)

func observe_voice(seat: int, line: String, fresh: bool, delta: float) -> void:
	if cast_voice == null:
		return
	cast_voice.observe(seat,line,fresh)
	var target := DUCK_DB if cast_voice.speaking() else MUSIC_DB
	music_player.volume_db = move_toward(music_player.volume_db,target,60.0*clampf(delta,0.0,0.1))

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
	if step_player.stream != null:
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
	if action_player.stream != null:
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
	if cue.stream != null:
		cue.play()

static func _bank_smoke() -> void:
	# Test-only silent PCM fixture; never used for playback or shipped.
	var dir := "user://audio-bank-smoke-"+str(Time.get_ticks_usec())
	assert(DirAccess.make_dir_recursive_absolute(dir) == OK)
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 48000
	sample.stereo = true
	var data := PackedByteArray()
	data.resize(4800*4)
	sample.data = data
	assert(sample.save_to_wav(dir.path_join("bed.wav")) == OK)
	var manifest := {"schema":1,"reviewed":true,"rights_checked":true,
		"assets":{"bed":{"sha256":FileAccess.get_sha256(dir.path_join("bed.wav"))}}}
	var file := FileAccess.open(dir.path_join("bank.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest))
	file.close()
	var loaded := load_bank(dir)
	assert(loaded.size() == 1)
	assert(loaded["bed"].stereo and loaded["bed"].loop_end == 4800 and loaded["bed"].loop_mode == AudioStreamWAV.LOOP_FORWARD)
	manifest["assets"]["bed"]["sha256"] = "wrong"
	file = FileAccess.open(dir.path_join("bank.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest))
	file.close()
	assert(load_bank(dir).is_empty())
	DirAccess.remove_absolute(dir.path_join("bed.wav"))
	DirAccess.remove_absolute(dir.path_join("bank.json"))
	DirAccess.remove_absolute(dir)
	print("AUDIO BANK SMOKE PASS: reviewed WAV loaded with correct loop; tamper rejected")

static func smoke() -> void:
	_bank_smoke()
	CastVoice.smoke()
	var shipped := load_bank(ProjectSettings.globalize_path("res://audio-local"))
	assert(shipped.size() == ASSET_IDS.size(), "Shipped audio bank missing or invalid")
	for ident in ASSET_IDS:
		var sample: AudioStreamWAV = shipped[ident]
		assert(sample.stereo == (ident in ["bed","music"]))
		assert(sample.loop_mode == (AudioStreamWAV.LOOP_FORWARD if ident in ["bed","music","air","motor"] else AudioStreamWAV.LOOP_DISABLED))
	print("SHIPPED AUDIO BANK SMOKE PASS: all 12 reviewed WAVs loaded")
	FootstepClock.smoke()
	assert(load_bank("user://nonexistent-reviewed-bank").is_empty())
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
	print("AUDIO MIX SMOKE PASS: no fallback tones, bounded action cues")
	unit.free()
	print("NATIVE AUDIO SMOKE PASS: reviewed bank, deduplication, gap and reconnect suppression")
