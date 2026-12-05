"""One-command supervised local Rainline broadcast; never starts OBS."""
import argparse
import os
from pathlib import Path
import socket
import sys
import uuid

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))


def prepare(root, model, fps, godot):
    from settings import AppSettings, default_profiles

    # Keep the original profile and checkpoint intact, and never reuse
    # telemetry or configuration files belonging to a previous session.
    run_id = uuid.uuid4().hex
    config = root / "data" / f"rainline-stream-{run_id}.json"
    telemetry = root / "artifacts" / f"rainline-stream-{run_id}.jsonl"
    settings = AppSettings.load(root / "config.json")
    settings.player_profiles = default_profiles()[:4]
    for profile in settings.player_profiles:
        profile["model"] = model
    settings.allow_multiple_instances = False
    settings.start_paused = False
    settings.ai_lounge_enabled = True
    settings.save(config)
    telemetry.parent.mkdir(parents=True, exist_ok=True)
    return ["--config", str(config), "--godot", godot, "--rtx",
            "--fps", str(fps), "--3d-side-tables", "--model-lounge-orders",
            "--native-audio", "--require-ollama", "--recording-telemetry",
            str(telemetry)]


def main(argv=None):
    import shutil
    import requests

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", default="qwen2.5:7b")
    parser.add_argument("--fps", type=int, choices=(30, 60), default=30)
    parser.add_argument("--godot")
    args = parser.parse_args(argv)
    os.chdir(ROOT)
    portable = Path.home() / "Downloads/Godot472/Godot_v4.7.2-stable_win64_console.exe"
    godot = shutil.which(args.godot) if args.godot else (
        str(portable) if portable.is_file() else shutil.which("godot") or shutil.which("godot4"))
    if not godot:
        print("Godot not found; supply --godot.", file=sys.stderr)
        return 2
    with socket.socket() as probe:
        probe.settimeout(0.25)
        if probe.connect_ex(("127.0.0.1", 8765)) == 0:
            print("Close the current Rainline instance before relaunching.", file=sys.stderr)
            return 2
    # Force the stream profile to use the local model endpoint, not any
    # previously configured remote service. No prompts or tokens are logged.
    for variable, endpoint in (("OLLAMA_API_URL", "chat"),
                               ("OLLAMA_LIST_URL", "tags"),
                               ("OLLAMA_GENERATE_URL", "generate")):
        os.environ[variable] = "http://127.0.0.1:11434/api/" + endpoint
    try:
        with requests.Session() as session:
            session.trust_env = False
            reply = session.get(os.environ["OLLAMA_LIST_URL"], timeout=5)
            reply.raise_for_status()
            available = {m.get("name") for m in reply.json().get("models", [])}
            if args.model not in available:
                print(f"Model not installed: {args.model}. Pull it in Ollama first.", file=sys.stderr)
                return 2
            print(f"Warming local model {args.model}...", flush=True)
            reply = session.post(os.environ["OLLAMA_API_URL"], json={
                "model": args.model, "messages": [{"role": "user", "content": "Return a JSON object with status ok."}],
                "format": "json", "stream": False, "keep_alive": "10m",
                "options": {"num_predict": 32, "temperature": 0},
            }, timeout=(3, 90))
            reply.raise_for_status()
            if not reply.json().get("message", {}).get("content", "").strip():
                raise ValueError("Empty model response")
        launch_args = prepare(ROOT, args.model, args.fps, godot)
    except (requests.RequestException, OSError, ValueError, TypeError, AttributeError) as exc:
        print(f"Stream setup failed: {exc}", file=sys.stderr)
        return 2
    print("Telemetry: " + launch_args[-1], flush=True)
    from scripts import start_rainline
    return start_rainline.main(launch_args)


if __name__ == "__main__":
    raise SystemExit(main())
