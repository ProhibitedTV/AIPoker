import subprocess
import sys
from unittest.mock import Mock, call

import pytest

from main import _pid_is_running
from scripts import start_rainline


def test_live_process_probe_is_read_only():
    proc = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
    try:
        assert _pid_is_running(proc.pid)
        assert proc.poll() is None
    finally:
        proc.terminate()
        proc.wait(timeout=5)
    assert not _pid_is_running(proc.pid)


def test_launcher_keeps_extra_games_opt_in(tmp_path):
    defaults = start_rainline.engine_command(start_rainline.parse_args([]))
    assert defaults[-1] == "--broadcast-3d"
    config = tmp_path / "local settings.json"
    extras = start_rainline.engine_command(start_rainline.parse_args([
        "--config", str(config), "--3d-side-tables", "--model-lounge-orders",
    ]))
    assert extras[-4:] == ["--config", str(config), "--3d-side-tables", "--model-lounge-orders"]


def test_viewer_requests_native_1080p_unless_preview_is_explicit():
    default = start_rainline.viewer_command("godot", start_rainline.parse_args([]))
    preview = start_rainline.viewer_command("godot", start_rainline.parse_args(["--preview-720p"]))
    assert default[:3] == ["godot", "--resolution", "1920x1080"]
    assert preview[:3] == ["godot", "--resolution", "1280x720"]
    assert default[3:5] == preview[3:5] == ["--max-fps", "30"]
    assert default[-3:] == ["--", "--live", "--capture-1080p"]
    assert preview[-2:] == ["--", "--live"]


def test_rtx_mode_changes_only_the_viewer_and_keeps_1080p():
    normal = start_rainline.parse_args([])
    rtx = start_rainline.parse_args(["--rtx"])
    assert start_rainline.engine_command(normal) == start_rainline.engine_command(rtx)
    cmd = start_rainline.viewer_command("godot", rtx)
    split = cmd.index("--")
    assert cmd[1:3] == ["--resolution", "1920x1080"]
    assert cmd[split-4:split] == ["--rendering-method", "forward_plus", "--rendering-driver", "vulkan"]
    assert cmd[split+1:] == ["--live", "--rtx-effects", "--capture-1080p"]
    assert "--rtx-effects" not in start_rainline.viewer_command("godot", normal)


def test_sixty_fps_is_opt_in_and_does_not_change_engine():
    normal = start_rainline.parse_args([])
    sixty = start_rainline.parse_args(["--fps", "60", "--rtx"])
    assert start_rainline.viewer_command("godot", sixty)[3:5] == ["--max-fps", "60"]
    assert start_rainline.engine_command(normal) == start_rainline.engine_command(sixty)


def test_live_lighting_override_does_not_change_engine_or_renderer():
    rtx = start_rainline.parse_args(["--rtx"])
    bypass = start_rainline.parse_args(["--rtx", "--no-baked-venue"])
    assert start_rainline.engine_command(rtx) == start_rainline.engine_command(bypass)
    expected = start_rainline.viewer_command("godot", rtx)
    command = start_rainline.viewer_command("godot", bypass)
    assert command.count("--no-baked-venue") == 1
    command.remove("--no-baked-venue")
    assert command == expected


def test_recording_telemetry_only_changes_viewer(tmp_path):
    target = tmp_path / "timing log.jsonl"
    baseline = start_rainline.parse_args([])
    enabled = start_rainline.parse_args(["--recording-telemetry", str(target)])
    assert start_rainline.engine_command(enabled) == start_rainline.engine_command(baseline)
    cmd = start_rainline.viewer_command("godot", enabled)
    assert f"--recording-telemetry={target.resolve()}" in cmd[cmd.index("--")+1:]
    assert not target.exists()


def test_native_audio_can_run_with_recording_telemetry(tmp_path):
    target = tmp_path / "rehearsal.jsonl"
    normal = start_rainline.parse_args([])
    baseline = start_rainline.parse_args(["--recording-telemetry", str(target)])
    enabled = start_rainline.parse_args(["--recording-telemetry", str(target), "--native-audio"])
    assert start_rainline.engine_command(normal) == start_rainline.engine_command(enabled)
    assert "--native-audio" not in start_rainline.viewer_command("godot", normal)
    base_viewer = start_rainline.viewer_command("godot", baseline)
    viewer = start_rainline.viewer_command("godot", enabled)
    assert viewer.index("--native-audio") > viewer.index("--")
    viewer.remove("--native-audio")
    assert viewer == base_viewer


@pytest.mark.parametrize(
    "engine_codes, viewer_code, expected, message",
    [
        ([None, 0], None, 1, "engine stopped unexpectedly (exit code 0)"),
        ([None, 7], None, 7, "engine stopped unexpectedly (exit code 7)"),
        ([None], 9, 9, "viewer exited with code 9"),
        ([None], 0, 0, ""),
    ],
)
def test_launcher_reports_only_unexpected_exits(
    monkeypatch, capsys, engine_codes, viewer_code, expected, message,
):
    engine = Mock()
    engine.poll.side_effect = engine_codes
    viewer = Mock()
    viewer.poll.return_value = viewer_code
    probe = Mock()
    probe.__enter__ = Mock(return_value=probe)
    probe.__exit__ = Mock(return_value=False)
    probe.connect_ex.return_value = 1  # No competing loopback feed.
    monkeypatch.setattr(start_rainline.socket, "socket", lambda: probe)
    monkeypatch.setattr(start_rainline.shutil, "which", lambda _: "godot")
    monkeypatch.setattr(start_rainline.subprocess, "Popen", Mock(side_effect=[engine, viewer]))
    monkeypatch.setattr(start_rainline, "wait_for_engine", Mock(return_value=[]))
    monkeypatch.setattr(start_rainline, "print_human", Mock())
    monkeypatch.setattr(start_rainline.time, "sleep", Mock())
    cleanup = Mock()
    monkeypatch.setattr(start_rainline, "stop_child", cleanup)

    assert start_rainline.main([]) == expected
    err = capsys.readouterr().err
    if message:
        assert message in err
    else:
        assert not err
    assert cleanup.call_args_list == [call(viewer), call(engine, engine=True)]
