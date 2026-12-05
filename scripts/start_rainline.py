"""Start the private Rainline engine and Godot viewer; never start OBS."""

import argparse
import os
from pathlib import Path
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time

if __package__:
    from .production_preflight import check_rainline_feed, print_human
else:
    from production_preflight import check_rainline_feed, print_human


ROOT = Path(__file__).resolve().parents[1]
FEED = "http://127.0.0.1:8765"


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--require-ollama", action="store_true", help="Wait for a real Ollama poker decision before opening the viewer")
    parser.add_argument("--config", type=Path, help="Optional settings file (default: config.json in the repository)")
    parser.add_argument("--godot", help="Godot 4 executable or full path")
    parser.add_argument("--preview-720p", action="store_true", help="Use a smaller local preview instead of the 1080p capture window")
    parser.add_argument("--fps", type=int, choices=(30, 60), default=30,
                        help="Viewer render cap; 30 leaves GPU time for local models and OBS")
    parser.add_argument("--rtx", action="store_true",
                        help="Use Forward+ with restrained bloom and ambient occlusion (Vulkan GPU required)")
    parser.add_argument("--no-baked-venue", action="store_true",
                        help="Keep Forward+ effects but use live-only architectural lighting")
    parser.add_argument("--qwen-voice", action="store_true", help="Use a separate local Rainline Qwen speech worker")
    parser.add_argument("--native-audio", action="store_true", help="Enable synthesized spatial ambience and game cues in Godot")
    parser.add_argument("--recording-telemetry", type=Path, help="Write a new JSONL viewer timing log (no OBS or model contents)")
    parser.add_argument("--3d-side-tables", dest="side_tables", action="store_true")
    parser.add_argument("--model-lounge-orders", action="store_true")
    return parser.parse_args(argv)


def engine_command(args):
    command = [sys.executable, str(ROOT / "main.py"), "--broadcast-3d"]
    if args.config is not None:
        command.extend(["--config", str(args.config.resolve())])
    if args.side_tables:
        command.append("--3d-side-tables")
    if args.model_lounge_orders:
        command.append("--model-lounge-orders")
    return command


def viewer_command(godot, args):
    size = "1280x720" if args.preview_720p else "1920x1080"
    command = [godot, "--resolution", size, "--max-fps", str(args.fps),
               "--path", str(ROOT / "godot-broadcast")]
    if args.rtx:
        command.extend(["--rendering-method", "forward_plus", "--rendering-driver", "vulkan"])
    command.extend(["--", "--live"])
    if args.rtx:
        command.append("--rtx-effects")
    if args.no_baked_venue:
        command.append("--no-baked-venue")
    if args.qwen_voice:
        command.append("--qwen-voice")
    if args.native_audio:
        command.append("--native-audio")
    if args.recording_telemetry is not None:
        command.append(f"--recording-telemetry={args.recording_telemetry.resolve()}")
    if not args.preview_720p:
        command.append("--capture-1080p")
    return command


def wait_for_engine(engine, timeout=25, strict_ollama=False, owner_file=None):
    deadline = time.monotonic() + timeout
    expected_pid = engine.pid if owner_file is None else None
    last_failures = []
    while time.monotonic() < deadline:
        if engine.poll() is not None:
            raise RuntimeError(f"Rainline engine exited before startup (code {engine.returncode}).")
        if expected_pid is None:
            try:
                payload = owner_file.read_text(encoding="ascii")
                # The child may still be writing the file. Only accept a complete PID.
                if payload.endswith("\n"):
                    pid = int(payload)
                    if pid > 0:
                        expected_pid = pid
            except (OSError, ValueError):
                pass
            if expected_pid is None:
                time.sleep(0.25)
                continue
        checks = check_rainline_feed(FEED, expected_pid=expected_pid, strict_ollama=strict_ollama)
        last_failures = [check.detail for check in checks if check.status == "fail"]
        if not last_failures:
            return checks
        time.sleep(0.25)
    if expected_pid is None:
        raise RuntimeError("Rainline engine did not report its process ID in time.")
    message = "Rainline did not produce a valid feed and verified Ollama decision in time." if strict_ollama else "Rainline did not open a valid feed in time."
    raise RuntimeError(" ".join([message, *last_failures]))


def stop_child(child, *, engine=False):
    if child is None or child.poll() is not None:
        return
    try:
        if engine:
            sig = signal.CTRL_BREAK_EVENT if sys.platform == "win32" else signal.SIGINT
            try:
                child.send_signal(sig)
            except OSError:
                child.terminate()
        else:
            child.terminate()
        child.wait(timeout=5)
    except subprocess.TimeoutExpired:
        child.kill()
        child.wait()
    except ProcessLookupError:
        pass


def main(argv=None):
    args = parse_args(argv)
    godot = shutil.which(args.godot) if args.godot else (shutil.which("godot") or shutil.which("godot4"))
    if not godot:
        print("Godot 4 not found. Put it on PATH or pass --godot with its full path.", file=sys.stderr)
        return 2
    if args.config is not None and not args.config.is_file():
        print(f"Settings file not found: {args.config}", file=sys.stderr)
        return 2
    if args.recording_telemetry is not None:
        target = args.recording_telemetry.resolve()
        if target.exists() or not target.parent.is_dir():
            print("Telemetry requires a new file in an existing directory.", file=sys.stderr)
            return 2
    with socket.socket() as probe:
        probe.settimeout(0.25)
        if probe.connect_ex(("127.0.0.1", 8765)) == 0:
            print("Port 8765 is already occupied. Close the existing feed first; nothing was replaced.", file=sys.stderr)
            return 2
    engine = viewer = None
    try:
        flags = subprocess.CREATE_NEW_PROCESS_GROUP if sys.platform == "win32" else 0
        with tempfile.TemporaryDirectory(prefix="rainline-start-") as startup_dir:
            owner_file = Path(startup_dir) / "owner.pid"
            # On Windows Popen.pid can be the venv redirector; the child reports
            # its own PID privately so both published endpoints must match it.
            engine = subprocess.Popen(
                [*engine_command(args), "--rainline-owner-file", str(owner_file)],
                cwd=ROOT,
                creationflags=flags,
                env={**os.environ, "RAINLINE_GODOT_BIN": str(Path(godot).resolve())},
            )
            checks = wait_for_engine(
                engine,
                timeout=90 if args.require_ollama else 25,
                strict_ollama=args.require_ollama,
                owner_file=owner_file,
            )
        print_human(checks)
        print("Capture the Godot window in OBS. This launcher does not start OBS or stream.", flush=True)
        viewer = subprocess.Popen(viewer_command(godot, args), cwd=ROOT)
        while True:
            engine_code = engine.poll()
            if engine_code is not None:
                print(
                    f"Rainline engine stopped unexpectedly (exit code {engine_code}). "
                    "Check the engine output above before restarting the rehearsal.",
                    file=sys.stderr,
                )
                return engine_code or 1
            viewer_code = viewer.poll()
            if viewer_code is not None:
                if viewer_code:
                    print(
                        f"Rainline Godot viewer exited with code {viewer_code}. "
                        "Check the Godot output above before restarting the rehearsal.",
                        file=sys.stderr,
                    )
                return viewer_code
            time.sleep(0.25)
    except KeyboardInterrupt:
        return 0
    except (OSError, RuntimeError) as exc:
        print(exc, file=sys.stderr)
        return 2
    finally:
        try:
            stop_child(viewer)
        finally:
            stop_child(engine, engine=True)


if __name__ == "__main__":
    raise SystemExit(main())
