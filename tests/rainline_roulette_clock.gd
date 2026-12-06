extends SceneTree
const Roulette = preload("res://roulette_set.gd")
const Motion = preload("res://roulette_ball_motion.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var wheel := Roulette.new()
	root.add_child(wheel)
	var frame := {"hand":52, "seat":2, "note":"spin", "pick":"red",
		"spin_started_ms":Time.get_unix_time_from_system() * 1000.0 - 4400.0}
	assert(wheel.present(frame, 10000) == "WHEEL IN MOTION")
	assert(wheel.spin_anchored and wheel.motion.ticks >= 1050)
	assert(wheel.result.text.is_empty() and wheel.landed == -1)
	var prior: Vector3 = wheel.ball.position
	frame["spin_started_ms"] = Time.get_unix_time_from_system() * 1000.0 + 50000.0
	wheel.present(frame, 10250)
	assert(wheel.ball.position.distance_to(prior) > 0.05 and wheel.spin_offset_ms > 4000)
	wheel.present(frame, 12400)
	assert(wheel.motion.ticks == int(floor(Motion.SPIN_SECONDS / Motion.DT)))
	frame.merge({"note":"win","number":32,"color":"red","delta":10,"settled":true}, true)
	assert(wheel.present(frame, 12600) == "BALL SETTLING")
	assert(is_equal_approx(wheel.motion.capture_start, Motion.SPIN_SECONDS))
	assert(wheel.present(frame, 13600) == "32 / RED / WIN / +10 CHIPS")
	wheel.clear()
	assert(wheel.present(frame, 13800) == "32 / RED / WIN / +10 CHIPS")
	assert(wheel.motion.capture_start < 0.0)
	wheel.clear()
	frame["settled"] = false
	frame["note"] = "spin"
	wheel.present(frame, 15000)
	assert(not wheel.spin_anchored and wheel.motion.ticks == 0)
	print("ROULETTE CLOCK PASS")
	quit()
