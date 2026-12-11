import os
from pathlib import Path
import socket
import subprocess
import sys
import sysconfig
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
    monkeypatch.setattr(start_rainline, "resolve_godot", lambda _: "godot")
    launch = Mock(side_effect=[engine, viewer])
    monkeypatch.setattr(start_rainline.subprocess, "Popen", launch)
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
    command = launch.call_args_list[0].args[0]
    assert command[-2] == "--rainline-owner-file"
    owner_file = Path(command[-1])
    assert start_rainline.wait_for_engine.call_args.kwargs["owner_file"] == owner_file
    assert not owner_file.parent.exists()



def test_redirector_pid_is_not_used_as_feed_owner(tmp_path, monkeypatch):
    from scripts.production_preflight import CheckResult

    owner_file = tmp_path / "owner.pid"
    owner_file.write_text("661", encoding="ascii")  # Partial write.
    engine = Mock(pid=550)
    engine.poll.return_value = None
    probe = Mock(side_effect=[
        [CheckResult("live.feed_owner", "fail", "Stale feed PID")],
        [CheckResult("live.feed_owner", "pass", "Current engine PID")],
    ])
    monkeypatch.setattr(start_rainline, "check_rainline_feed", probe)
    sleeps = Mock(side_effect=[None, None])

    def advance(delay):
        if not sleeps.called:
            probe.assert_not_called()
            owner_file.write_text("6619\n", encoding="ascii")
        sleeps(delay)

    monkeypatch.setattr(start_rainline.time, "sleep", advance)
    assert start_rainline.wait_for_engine(engine, strict_ollama=True, owner_file=owner_file)[0].status == "pass"
    assert probe.call_args_list == [
        call(start_rainline.FEED, expected_pid=6619, strict_ollama=True),
        call(start_rainline.FEED, expected_pid=6619, strict_ollama=True),
    ]


def test_missing_private_pid_never_accepts_unowned_feed(tmp_path, monkeypatch):
    engine = Mock(pid=550)
    engine.poll.return_value = None
    probe = Mock()
    monkeypatch.setattr(start_rainline, "check_rainline_feed", probe)
    monotonic = Mock(side_effect=[0, 0, 2])
    monkeypatch.setattr(start_rainline.time, "monotonic", monotonic)
    monkeypatch.setattr(start_rainline.time, "sleep", Mock())
    with pytest.raises(RuntimeError, match="did not report its process ID"):
        start_rainline.wait_for_engine(engine, timeout=1, owner_file=tmp_path / "missing.pid")
    probe.assert_not_called()



@pytest.mark.skipif(sys.platform != "win32", reason="Exercises the native Windows venv redirector")
def test_windows_venv_redirector_real_feed(tmp_path):
    from settings import AppSettings

    with socket.socket() as probe:
        probe.settimeout(0.2)
        assert probe.connect_ex(("127.0.0.1", 8765)) != 0, "refusing to touch an existing feed"
    venv = tmp_path / "isolated venv"
    subprocess.run([sys.executable, "-m", "venv", "--without-pip", str(venv)],
                   check=True, timeout=30)
    env = os.environ.copy()
    env["PYTHONPATH"] = os.pathsep.join(dict.fromkeys(
        sysconfig.get_path(key) for key in ("purelib", "platlib")
    ))
    env["PYTHONNOUSERSITE"] = "1"
    # No live models or external requests are necessary for this native test.
    for key, path in (("OLLAMA_API_URL", "chat"), ("OLLAMA_LIST_URL", "tags"),
                      ("OLLAMA_GENERATE_URL", "generate")):
        env[key] = "http://127.0.0.1:1/api/" + path
    settings = AppSettings(
        start_paused=True,
        stats_path=str(tmp_path / "stats.json"),
        single_instance_lock_path=str(tmp_path / "instance.pid"),
        checkpoint_path=str(tmp_path / "checkpoint.json"),
        hand_history_path=str(tmp_path / "hands.jsonl"),
        voice_clip_cache_path=str(tmp_path / "voice"),
        audio_cache_path=str(tmp_path / "audio"),
    )
    config = tmp_path / "settings.json"
    settings.save(config)
    owner = tmp_path / "owner.pid"
    engine = subprocess.Popen(
        [str(venv / "Scripts" / "python.exe"), "-B", str(start_rainline.ROOT / "main.py"),
         "--config", str(config), "--broadcast-3d", "--rainline-owner-file", str(owner)],
        cwd=tmp_path, env=env, creationflags=subprocess.CREATE_NEW_PROCESS_GROUP,
    )
    try:
        checks = start_rainline.wait_for_engine(engine, timeout=25, owner_file=owner)
        assert int(owner.read_text(encoding="ascii")) != engine.pid
        assert {c.name: c.status for c in checks}["live.feed_owner"] == "pass"
    finally:
        start_rainline.stop_child(engine, engine=True)
