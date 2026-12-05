import subprocess
import sys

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
    assert default[-3:] == ["--", "--live", "--capture-1080p"]
    assert preview[-2:] == ["--", "--live"]
