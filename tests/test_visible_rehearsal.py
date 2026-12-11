import pytest

from scripts.godot_rainline_rehearsal import audit_text, fixture_decision, parse_args, viewer_args, wait_summary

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


def test_compatibility_is_opt_in_and_does_not_enable_rtx_effects(tmp_path):
    args = parse_args(["--visible", "--renderer", "compatibility"])
    cmd = viewer_args("godot", args.visible, tmp_path / "tour.jsonl", args.renderer)
    assert "gl_compatibility" in cmd and "opengl3" in cmd
    assert "--capture-1080p" in cmd and "--native-audio" in cmd
    assert "--rtx-effects" not in cmd and "vulkan" not in cmd
    assert "--rtx-effects" in viewer_args("godot", True, tmp_path / "default.jsonl")
    with pytest.raises(SystemExit):
        parse_args(["--renderer", "compatibility"])


def test_timeout_reports_stale_feed_last_shot_and_backend_failure():
    message = wait_summary({"side_slots hand=1 fresh=true"},
                           ["FEED orbit_control fresh=true", "FEED wide fresh=false"],
                           [RuntimeError("fixture backend stopped")], 1, 32)
    assert "side_slots hand=1 fresh=true" in message
    assert "stale feed events: 1" in message
    assert "orbit_control" in message and "fixture backend stopped" in message


def test_first_handoff_is_opt_in():
    assert not parse_args([]).first_handoff_only
    assert parse_args(["--first-handoff-only"]).first_handoff_only


def test_feed_matching_accepts_the_real_return_camera_typography():
    line = "FEED orbit_walk hand=1 fresh=true ranks=0 hud=[ATLAS / ORBIT ARCADE / RETURNING TO HOLD\u2019EM]"
    assert "RETURNING TO HOLD'EM" not in line
    assert "RETURNING TO HOLD'EM" in audit_text(line)
