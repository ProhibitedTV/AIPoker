extends Node
## Hash-checked fixed-text offline voice playback. No live TTS or model output.
const Talk = preload("res://table_talk.gd")
const CAST := ["atlas","vega","nova","echo"]
var clips: Dictionary = {}
var player: AudioStreamPlayer
var active_key := ""

static func load_clips(directory: String) -> Dictionary:
	var result := {}
	var path := directory.path_join("voices.json")
	if not FileAccess.file_exists(path):
		return result
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not manifest is Dictionary or manifest.get("schema") != 1 or manifest.get("reviewed") != true or manifest.get("rights_checked") != true:
		return result
	var entries: Variant = manifest.get("assets")
	if not entries is Dictionary:
		return result
	for seat in range(CAST.size()):
		for index in range(Talk.LINES[seat].size()):
			var ident: String = CAST[seat] + "_" + str(index)
			var record: Variant = entries.get(ident)
			if not record is Dictionary or record.get("text") != Talk.LINES[seat][index] or record.get("seat") != seat:
				continue
			var wav := directory.path_join(ident+".wav")
			if not FileAccess.file_exists(wav):
				continue
			var file := FileAccess.open(wav,FileAccess.READ)
			if file == null or file.get_length() > 512*1024:
				continue
			file.close()
			if record.get("sha256") != FileAccess.get_sha256(wav):
				continue
			var sample := AudioStreamWAV.load_from_file(wav)
			if sample == null or sample.stereo or sample.mix_rate != 48000 or sample.format != AudioStreamWAV.FORMAT_16_BITS:
				continue
			if sample.get_length() < 0.25 or sample.get_length() > float(Talk.DISPLAY_MS)/1000.0:
				continue
			sample.loop_mode = AudioStreamWAV.LOOP_DISABLED
			result[ident] = sample
	return result

func setup() -> void:
	var directory := OS.get_environment("RAINLINE_VOICE_DIR")
	if directory.is_empty():
		directory = ProjectSettings.globalize_path("res://voice-local")
	clips = load_clips(directory)
	player = AudioStreamPlayer.new()
	player.volume_db = -1.0
	add_child(player)
	print("RAINLINE VOICES: %d/16 reviewed clips loaded; missing clips remain captions only" % clips.size())

static func key_for(seat: int, line: String) -> String:
	if seat < 0 or seat >= CAST.size():
		return ""
	var index: int = Talk.LINES[seat].find(line)
	return "" if index < 0 else CAST[seat] + "_" + str(index)

func observe(seat: int, line: String, fresh: bool) -> void:
	var key := key_for(seat,line) if fresh else ""
	if key == active_key:
		return
	active_key = key
	if player == null:
		return
	player.stop()
	player.stream = clips.get(key)
	if player.stream != null:
		player.play()

func speaking() -> bool:
	return player != null and player.playing

static func smoke() -> void:
	assert(key_for(0,Talk.LINES[0][0]) == "atlas_0")
	assert(key_for(3,Talk.LINES[3][3]) == "echo_3")
	assert(key_for(-1,"").is_empty())
	assert(key_for(1,Talk.LINES[0][0]).is_empty())
	assert(load_clips("user://missing-rainline-voices").is_empty())
	var dir := "user://voice-bank-smoke-"+str(Time.get_ticks_usec())
	assert(DirAccess.make_dir_recursive_absolute(dir) == OK)
	var sample := AudioStreamWAV.new()
	sample.mix_rate = 48000
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(48000*2)
	sample.data = data
	var wav := dir.path_join("atlas_0.wav")
	assert(sample.save_to_wav(wav) == OK)
	var record := {"text":Talk.LINES[0][0],"seat":0,"sha256":FileAccess.get_sha256(wav)}
	var manifest := {"schema":1,"reviewed":true,"rights_checked":true,"assets":{"atlas_0":record}}
	var path := dir.path_join("voices.json")
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest))
	f.close()
	assert(load_clips(dir).size() == 1)
	record["text"] = "wrong text"
	f = FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest))
	f.close()
	assert(load_clips(dir).is_empty())
	DirAccess.remove_absolute(wav)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	print("CAST VOICE SMOKE PASS: fixed cue mapping and reviewed hash/text gate")
