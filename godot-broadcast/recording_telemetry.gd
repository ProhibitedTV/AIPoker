extends RefCounted
## Opt-in live-process timing witness. Not GPU timing or OBS capture evidence.
var file: FileAccess
var last_us := -1
var start_us := -1
var frames := 0
var slow := 0
var max_us := 0
var stale := 0
var stale_us := 0
var target_us := 33333.333
var shots: Dictionary = {}
var prior_shot := ""
var prior_fresh := false

func open_log(path: String, fps: int) -> bool:
	if path.is_empty() or FileAccess.file_exists(path):
		return false
	file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var target := fps if fps > 0 else 60
	target_us = 1000000.0 / target
	file.store_line(JSON.stringify({"type":"header","schema":1,"target_fps":target,
		"render_cap":fps,"renderer":RenderingServer.get_current_rendering_method(),
		"engine":Engine.get_version_info()["string"]}))
	file.flush()
	return true

func observe(now_us: int, shot: String, fresh: bool) -> Dictionary:
	if last_us < 0:
		last_us = now_us
		start_us = now_us
		prior_shot = shot
		prior_fresh = fresh
		return {}
	var elapsed := now_us - last_us
	if elapsed <= 0:
		return {}
	last_us = now_us
	frames += 1
	slow += int(float(elapsed) > target_us * 1.5)
	max_us = maxi(max_us, elapsed)
	stale += int(not prior_fresh)
	stale_us += elapsed if not prior_fresh else 0
	shots[prior_shot] = int(shots.get(prior_shot,0)) + 1
	prior_shot = shot
	prior_fresh = fresh
	if now_us - start_us < 1000000:
		return {}
	var result := {"type":"sample","elapsed_us":now_us-start_us,"frames":frames,
		"slow_frames":slow,"max_frame_us":max_us,"stale_frames":stale,
		"stale_us":stale_us,"shots":shots.duplicate()}
	start_us = now_us
	frames = 0
	slow = 0
	max_us = 0
	stale = 0
	stale_us = 0
	shots.clear()
	return result

func tick(now_us: int, shot: String, fresh: bool, event_sequence: int, model_source: String) -> void:
	if file == null:
		return
	var sample := observe(now_us,shot,fresh)
	if not sample.is_empty():
		sample["event_sequence"] = event_sequence
		sample["model_source"] = model_source
		file.store_line(JSON.stringify(sample))
		file.flush()

static func smoke() -> void:
	var probe = load("res://recording_telemetry.gd").new()
	probe.target_us = 1000000.0 / 30.0
	assert(probe.observe(0,"wide",true).is_empty())
	assert(probe.observe(33333,"wide",false).is_empty())
	var sample: Dictionary = probe.observe(1100000,"showdown",true)
	assert(sample["frames"] == 2 and sample["slow_frames"] == 1)
	assert(sample["stale_frames"] == 1 and sample["stale_us"] == 1066667)
	assert(sample["shots"]["wide"] == 2 and sample["elapsed_us"] == 1100000)
	assert(probe.observe(1133333,"showdown",true).is_empty())
	print("RECORDING TELEMETRY SMOKE PASS: monotonic intervals, stall and stale accounting")
