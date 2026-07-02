"""Runtime doctor for the OBS-first 24/7 AI Poker stream.

The checks here are intentionally read-only.  The Windows launcher can use the
results to decide whether it should repair the local venv or refuse to replace
a currently healthy live stream.
"""

from __future__ import annotations

import argparse
from dataclasses import asdict, dataclass
import json
from pathlib import Path
import socket
import subprocess
import sys
from urllib.error import HTTPError, URLError
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
PYTHON = "python.exe" if sys.platform.startswith("win") else "python"


@dataclass
class DoctorResult:
    name: str
    status: str
    detail: str


def result(name, status, detail):
    return DoctorResult(name=name, status=status, detail=detail)


def run_command(args, timeout=5):
    try:
        return subprocess.run(
            args,
            cwd=ROOT,
            text=True,
            capture_output=True,
            timeout=timeout,
            check=False,
        )
    except Exception as exc:
        return subprocess.CompletedProcess(args, 127, "", str(exc))


def fetch_json(url, timeout=4):
    with urlopen(url, timeout=timeout) as response:
        return json.loads(response.read().decode("utf-8", errors="replace"))


def venv_python():
    return ROOT / ".venv" / ("Scripts" if sys.platform.startswith("win") else "bin") / PYTHON


def check_python_runtime():
    exe = venv_python()
    if not exe.exists():
        return [result("venv.exists", "fail", f"{exe} does not exist.")]
    proc = run_command([str(exe), "-c", "import encodings, sys; print(sys.version)"])
    if proc.returncode != 0:
        detail = (proc.stderr or proc.stdout or "Python failed to import encodings.").strip()
        return [
            result("venv.exists", "pass", f"{exe} exists."),
            result("venv.healthy", "fail", detail[:260]),
        ]
    return [
        result("venv.exists", "pass", f"{exe} exists."),
        result("venv.healthy", "pass", proc.stdout.strip().splitlines()[0]),
    ]


def check_dependencies():
    exe = venv_python()
    if not exe.exists():
        return [result("deps.runtime", "fail", "Cannot inspect dependencies because .venv Python is missing.")]
    imports = ("requests",)
    checks = []
    for module in imports:
        proc = run_command([str(exe), "-c", f"import {module}; print('ok')"])
        checks.append(
            result(
                f"deps.{module}",
                "pass" if proc.returncode == 0 else "fail",
                f"{module} import ok." if proc.returncode == 0 else (proc.stderr or proc.stdout or f"{module} import failed.").strip()[:260],
            )
        )
    return checks


def check_assets(music_dir="music", sound_dir="sound_effects"):
    music = ROOT / music_dir
    sound = ROOT / sound_dir
    music_count = len([p for p in music.glob("*") if p.suffix.lower() in {".wav", ".mp3", ".ogg"}]) if music.exists() else 0
    sound_count = len([p for p in sound.glob("*") if p.suffix.lower() in {".wav", ".mp3", ".ogg"}]) if sound.exists() else 0
    return [
        result("assets.music", "pass" if music_count else "warn", f"{music_count} music track(s) found in {music}."),
        result("assets.effects", "pass" if sound_count else "warn", f"{sound_count} effect file(s) found in {sound}."),
    ]


def check_lock(path="data/aipoker.pid"):
    lock = ROOT / path
    if not lock.exists():
        return [result("lock.file", "pass", f"No lock file at {lock}.")]
    try:
        pid = int(lock.read_text(encoding="utf-8").strip().split()[0])
    except Exception:
        return [result("lock.file", "warn", f"Lock file exists but does not contain a readable PID: {lock}.")]
    if sys.platform.startswith("win"):
        proc = run_command(
            [
                "powershell",
                "-NoProfile",
                "-Command",
                f"if (Get-Process -Id {pid} -ErrorAction SilentlyContinue) {{ exit 0 }} else {{ exit 1 }}",
            ],
            timeout=4,
        )
        live = proc.returncode == 0
    else:
        live = Path(f"/proc/{pid}").exists()
    return [result("lock.file", "pass" if live else "warn", f"Lock PID {pid} appears {'live' if live else 'stale'} at {lock}.")]


def check_port(port=8765):
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    try:
        code = sock.connect_ex(("127.0.0.1", int(port)))
    finally:
        sock.close()
    if code == 0:
        return [result("port.overlay", "warn", f"127.0.0.1:{port} is already accepting connections.")]
    return [result("port.overlay", "pass", f"127.0.0.1:{port} is free.")]


def check_live_schema(url, expected_commit="", strict=False):
    if not url:
        return []
    checks = []
    try:
        state = fetch_json(f"{url.rstrip('/')}/state")
        health = fetch_json(f"{url.rstrip('/')}/health")
    except (HTTPError, URLError, TimeoutError, ValueError, OSError) as exc:
        return [result("live.server", "fail" if strict else "warn", f"Could not read live server: {exc}")]
    build = state.get("build") or {}
    flags = build.get("live_schema_flags") or {}
    checks.append(result("live.health", "pass" if (state.get("health") or {}).get("overall") in {"normal", "recovered", "notice"} else "warn", f"Health is {(state.get('health') or {}).get('overall')!r}; probe status {health.get('status')!r}."))
    checks.append(result("live.build", "pass" if build.get("schema_version") == 1 else ("fail" if strict else "warn"), f"Build commit is {build.get('git_commit', 'missing')}."))
    if expected_commit:
        live_commit = str(build.get("git_commit") or "")
        checks.append(result("live.commit", "pass" if live_commit and expected_commit.startswith(live_commit) else ("fail" if strict else "warn"), f"Live commit {live_commit or 'missing'}; expected {expected_commit}."))
    required = {
        "presentation_retention": bool(((state.get("presentation") or {}).get("retention") or {}).get("schema_version") == 1),
        "audio_mix_status": bool(((state.get("audio") or {}).get("mix_status") or {}).get("schema_version") == 1),
        "build_flags": bool(flags.get("presentation_retention") and flags.get("audio_mix_status")),
    }
    for name, ok in required.items():
        checks.append(result(f"live.schema.{name}", "pass" if ok else ("fail" if strict else "warn"), f"{name} is {'present' if ok else 'missing'} on the live /state."))
    return checks


def git_commit():
    proc = run_command(["git", "rev-parse", "--short=12", "HEAD"])
    return proc.stdout.strip() if proc.returncode == 0 else ""


def run_doctor(args):
    checks = []
    checks.extend(check_python_runtime())
    checks.extend(check_dependencies())
    checks.extend(check_assets(args.music_dir, args.sound_dir))
    checks.extend(check_lock(args.lock_path))
    checks.extend(check_port(args.port))
    checks.extend(check_live_schema(args.url, expected_commit=args.expected_commit or git_commit(), strict=args.strict_live_schema))
    return checks


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description="Diagnose AI Poker stream runtime readiness")
    parser.add_argument("--url", default="", help="Live server base URL, e.g. http://127.0.0.1:8765")
    parser.add_argument("--port", type=int, default=8765, help="Overlay port to inspect")
    parser.add_argument("--lock-path", default="data/aipoker.pid", help="PID lock file to inspect")
    parser.add_argument("--music-dir", default="music")
    parser.add_argument("--sound-dir", default="sound_effects")
    parser.add_argument("--expected-commit", default="", help="Expected git commit prefix for live schema checks")
    parser.add_argument("--strict-live-schema", action="store_true", help="Fail if live /state is missing build/retention/audio mix schema")
    parser.add_argument("--json", action="store_true")
    return parser.parse_args(argv)


def print_human(checks):
    order = {"fail": 0, "warn": 1, "pass": 2}
    for check in sorted(checks, key=lambda item: (order.get(item.status, 9), item.name)):
        print(f"[{check.status.upper()}] {check.name}: {check.detail}")
    print(f"\nRuntime doctor: {sum(1 for c in checks if c.status == 'fail')} failure(s), {sum(1 for c in checks if c.status == 'warn')} warning(s), {len(checks)} check(s).")


def main(argv=None):
    args = parse_args(argv)
    checks = run_doctor(args)
    if args.json:
        print(json.dumps([asdict(check) for check in checks], indent=2))
    else:
        print_human(checks)
    return 1 if any(check.status == "fail" for check in checks) else 0


if __name__ == "__main__":
    raise SystemExit(main())
