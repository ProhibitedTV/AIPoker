extends SceneTree
const Pit = preload("res://dice_pit.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var pit := Pit.new()
	root.add_child(pit)
	var frame := {"game":"craps","note":"point","pick":"pass_line","point":6,
		"dice":[3,3],"total":6,"settled":false}
	assert(pit.present(frame,1000) == "6 / PASS LINE / POINT 6")
	frame.merge({"note":"loss","dice":[2,5],"total":7,"settled":true,"delta":-10},true)
	assert(pit.present(frame,1100) == "7 / LOSS / -10 CHIPS")
	frame.merge({"note":"win","delta":10},true)
	assert(pit.present(frame,1200) == "RESULT UNAVAILABLE" and not pit.dice[0].visible)
	frame = {"game":"sic_bo","note":"loss","pick":"big","dice":[4,4,4],
		"triple":true,"total":12,"settled":true,"delta":-10}
	assert(pit.present(frame,1300) == "12 / LOSS / -10 CHIPS")
	frame.merge({"note":"win","delta":10,"triple":false},true)
	assert(pit.present(frame,1400) == "RESULT UNAVAILABLE" and not pit.dice[0].visible)
	frame.merge({"dice":[3,4,5],"total":12},true)
	assert(pit.present(frame,1500) == "12 / WIN / +10 CHIPS")
	frame["delta"] = -10
	assert(pit.present(frame,1600) == "RESULT UNAVAILABLE")
	var fixture: Variant = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	assert(fixture is Array and fixture.size() >= 900)
	for record: Dictionary in fixture:
		var faces: Array[int] = []
		faces.assign(record["dice"].map(func(n: Variant) -> int: return int(n)))
		if not Pit.valid_result(record, int(record["total"]), faces):
			printerr("Rejected engine outcome: ", record)
			quit(2)
			return
	print("DICE PAYOUT WIRE PASS: ", fixture.size(), " engine outcomes matched")
	quit()
