extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var voice = load("res://qwen_table_voice.gd").new()
	voice.endpoint = "http://127.0.0.1:%s/v1/rainline/line" % OS.get_cmdline_user_args()[0]
	root.add_child(voice)
	voice.audit = true
	voice.observe("first", 1, "Fast")
	await create_timer(0.5).timeout
	assert(not voice.busy and voice.audio.stream != null)
	var first: AudioStream = voice.audio.stream
	assert(first.get_length() > 0.1)
	voice.observe("second", 3, "Late")
	await create_timer(2.3).timeout
	assert(not voice.busy and voice.audio.stream == first)
	voice.observe("third", 0, "Canceled")
	await create_timer(0.05).timeout
	voice.observe("", -1, "")
	await create_timer(0.65).timeout
	assert(not voice.busy and voice.audio.stream == first and not voice.audio.playing)
	print("QWEN VOICE SMOKE PASS: Godot played valid PCM; late and changed-turn responses were dropped")
	quit()
