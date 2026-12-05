from scripts.godot_rainline_rehearsal import fixture_decision, parse_args, viewer_args

def test_visible_profile_has_actual_audio_and_forward_plus(tmp_path):
    args = parse_args(["--visible", "--godot", "godot.exe"])
    assert args.visible
    cmd = viewer_args(args.godot, True, tmp_path/"tour.jsonl")
    assert "--headless" not in cmd and "Dummy" not in cmd
    assert "1920x1080" in cmd and "forward_plus" in cmd and "--native-audio" in cmd
    assert "--capture-1080p" in cmd
    assert "--headless" in viewer_args("godot", False, tmp_path/"headless.jsonl")

def test_complete_poker_fixture_checks_and_calls():
    assert fixture_decision({"legal_actions":[{"action":"call"},{"action":"fold"}]}, True) == "call"
    assert fixture_decision({"legal_actions":[{"action":"check"},{"action":"fold"}]}, True) == "check"
    assert fixture_decision({"legal_actions":[{"action":"check"}]}, False) == "fold"
