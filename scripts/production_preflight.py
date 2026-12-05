"""Production preflight checks for Rainline 3D and legacy OBS."""

from __future__ import annotations

import argparse
from dataclasses import asdict, dataclass
import json
from pathlib import Path
import sys
import tempfile
from urllib.error import HTTPError, URLError
from urllib.request import urlopen

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from ollama_integration import get_available_models  # noqa: E402
from settings import AppSettings  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]


FORBIDDEN_CALLS_TO_ACTION = ("deposit", "cash out", "spin again")
REQUIRED_OVERLAY_MARKERS = (
    "AI POKER",
    "SIMULATION ONLY",
    "FICTIONAL CHIPS",
    "NO REAL MONEY",
    'id="casinoBumper"',
    'id="casinoRoom"',
    "renderCasinoRoom",
    'id="streamScene"',
    "renderStreamScene",
    'data-stream-scene="live_hand"',
    'id="audienceRibbon"',
    'id="winnerEngagement"',
    'id="broadcastRotator"',
    'id="lowerThird"',
    'data-lower-third-mode="table"',
    "renderLowerThird",
    "renderHauntTicker",
    "haunt-event",
    "body.lower-third-on .ticker.lower-third",
    'id="venueChip"',
    "venueThemeOn",
    "hud-minimal",
    "card.holo-card",
    'id="showrunnerFocus"',
    'id="voiceFlash"',
    "playVoiceClip",
    "speakTableTalkCue",
    "speakBartenderCue",
    "lastBartenderVoiceKey",
    "OBS readability pass",
    "50% preview scale",
    "persona-card",
    "personaCardMarkup",
    "personaMoment",
    'id="healthPill"',
    "OLLAMA LIVE",
    "MODEL FALLBACK",
    'id="lowerVoiceCaption"',
    "lt-voice-caption",
    "speakPriorityVoice",
    "voice_queue",
)


@dataclass
class CheckResult:
    name: str
    status: str
    detail: str


def _result(name, status, detail):
    return CheckResult(name=name, status=status, detail=detail)


def _fetch_text(url, timeout=4):
    with urlopen(url, timeout=timeout) as response:
        return response.read().decode("utf-8", errors="replace")


def _fetch_json(url, timeout=4):
    return json.loads(_fetch_text(url, timeout=timeout))


def _writable_parent(path):
    target = Path(path)
    parent = target if target.suffix == "" else target.parent
    parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(prefix=".aipoker-preflight-", dir=parent, delete=True):
        return True


def check_settings(settings):
    checks = []
    checks.append(_result("overlay.enabled", "pass" if settings.overlay_enabled else "fail", "OBS browser source is enabled." if settings.overlay_enabled else "Overlay is disabled; OBS will have no table source."))
    checks.append(_result("overlay.localhost", "pass" if settings.overlay_host in {"127.0.0.1", "localhost"} else "warn", f"Overlay host is {settings.overlay_host!r}. Keep public streams on localhost unless you add network hardening."))
    checks.append(_result("continuous.play", "pass" if settings.continuous_play else "warn", "Continuous play is enabled." if settings.continuous_play else "Single-hand mode is set; the 24/7 stream will stop."))
    checks.append(_result("simulation.disclaimer", "pass" if settings.overlay_disclaimer_enabled else "fail", "Simulation-only disclaimer is enabled." if settings.overlay_disclaimer_enabled else "Simulation disclaimer is disabled; public release should keep it visible."))
    checks.append(_result("director.layer", "pass" if settings.overlay_director_enabled else "warn", "Broadcast director layer is enabled." if settings.overlay_director_enabled else "Director moments are disabled; the overlay will be flatter."))
    checks.append(_result("showrunner.layer", "pass" if settings.overlay_showrunner_enabled else "warn", "Showrunner focus/voice layer is enabled." if settings.overlay_showrunner_enabled else "Showrunner focus layer is disabled; casual viewers may need more reading."))
    checks.append(_result("nonreader.labels", "pass" if settings.overlay_non_reader_mode else "warn", "Non-reader icon labels are enabled." if settings.overlay_non_reader_mode else "Non-reader helpers are disabled."))
    checks.append(_result("analysis.rotation", "pass" if settings.overlay_rotation_enabled else "warn", "OBS analysis rotator is enabled." if settings.overlay_rotation_enabled else "Analysis rotator is disabled; long sessions may feel repetitive."))
    checks.append(_result("safe.bumpers", "pass" if settings.casino_bumpers_enabled else "warn", "Safe casino-style bumpers are enabled." if settings.casino_bumpers_enabled else "Casino-style intermission variety is disabled."))
    checks.append(_result("casino.program", "pass" if settings.casino_program_enabled else "warn", "Night City casino programming blocks are enabled." if settings.casino_program_enabled else "AI-only blackjack/baccarat/lounges are disabled."))
    checks.append(_result("single.instance", "pass" if not settings.allow_multiple_instances else "warn", "Single-instance launch guard is enabled." if not settings.allow_multiple_instances else "Multiple instances are allowed; OBS/audio ownership can become confusing."))
    return checks


def check_paths(settings):
    checks = []
    for name, path in (
        ("stats.path", settings.stats_path),
        ("checkpoint.path", settings.checkpoint_path),
        ("hand.history.path", settings.hand_history_path),
        ("audio.cache.path", settings.audio_cache_path),
        ("voice.cache.path", settings.voice_clip_cache_path),
        ("instance.lock.path", settings.single_instance_lock_path),
    ):
        try:
            _writable_parent(path)
            checks.append(_result(name, "pass", f"Writable parent for {path}."))
        except OSError as exc:
            checks.append(_result(name, "fail", f"Cannot write near {path}: {exc}"))

    music_dir = Path(settings.music_path)
    sound_dir = Path(settings.sound_effects_path)
    music_count = len([path for path in music_dir.glob("*") if path.suffix.lower() in {".wav", ".mp3", ".ogg"}]) if music_dir.exists() else 0
    sound_count = len([path for path in sound_dir.glob("*") if path.suffix.lower() in {".wav", ".mp3", ".ogg"}]) if sound_dir.exists() else 0
    checks.append(_result("music.assets", "pass" if music_count else "warn", f"{music_count} music track(s) found in {music_dir}."))
    checks.append(_result("sound.assets", "pass" if sound_count else "warn", f"{sound_count} sound effect(s) found in {sound_dir}."))
    return checks


def check_static_overlay_source():
    checks = []
    text = (ROOT / "legacy_overlay.py").read_text(encoding="utf-8")
    missing = [marker for marker in REQUIRED_OVERLAY_MARKERS if marker not in text]
    checks.append(_result("overlay.markers", "pass" if not missing else "fail", "Static overlay contains required production markers." if not missing else f"Missing overlay markers: {', '.join(missing)}"))
    lowered = text.lower()
    forbidden = [term for term in FORBIDDEN_CALLS_TO_ACTION if term in lowered]
    checks.append(_result("overlay.no_wager_cta", "pass" if not forbidden else "fail", "No interactive wagering calls-to-action in overlay source." if not forbidden else f"Forbidden terms in overlay source: {', '.join(forbidden)}"))
    return checks


def check_ollama(strict=False):
    try:
        models = get_available_models(force=True)
    except Exception as exc:  # pragma: no cover - defensive only
        models = []
        detail = f"Ollama model discovery failed: {exc}"
    else:
        detail = f"{len(models)} local Ollama model(s) available." if models else "No local Ollama models currently visible; gameplay will use visible legal fallback until Ollama returns."
    if models:
        return [_result("ollama.models", "pass", detail)]
    return [_result("ollama.models", "fail" if strict else "warn", detail)]


def check_live_server(base_url, strict_ollama=False, strict_live_schema=False):
    base = base_url.rstrip("/")
    checks = []
    try:
        health = _fetch_json(f"{base}/health")
        state = _fetch_json(f"{base}/state")
        stream_info = _fetch_json(f"{base}/stream-info")
        overlay = _fetch_text(f"{base}/overlay")
    except (HTTPError, URLError, TimeoutError, ValueError, OSError) as exc:
        return [_result("live.server", "fail", f"Could not read live overlay server at {base}: {exc}")]

    checks.append(_result("live.health", "pass" if health.get("status") in {"ok", "warning"} else "fail", f"/health status is {health.get('status')!r}."))
    checks.append(_result("live.state_schema", "pass" if state.get("schema_version") == 2 else "fail", f"/state schema_version is {state.get('schema_version')!r}."))
    checks.append(_result("live.overlay_html", "pass" if "AI Poker Overlay" in overlay and "casinoBumper" in overlay and "casinoRoom" in overlay else "fail", "Overlay HTML includes the OBS show surface."))
    checks.append(_result("live.casino_state", "pass" if (state.get("casino") or {}).get("schema_version") == 1 else "fail", "Casino programming state is available on /state."))
    checks.append(_result("live.retention_state", "pass" if ((state.get("presentation") or {}).get("retention") or {}).get("schema_version") == 1 else "fail", "Viewer-retention director state is available on /state."))
    checks.append(_result("live.audio_mix_status", "pass" if ((state.get("audio") or {}).get("mix_status") or {}).get("schema_version") == 1 else "fail", "OBS audio mix status is available on /state."))
    build = state.get("build") or {}
    flags = build.get("live_schema_flags") or {}
    build_ok = build.get("schema_version") == 1
    flags_ok = bool(flags.get("presentation_retention") and flags.get("audio_mix_status"))
    voice_queue_ok = isinstance(((state.get("presentation") or {}).get("voice_queue")), list)
    show_clock = stream_info.get("show_clock") or {}
    checks.append(_result("live.build_state", "pass" if build_ok else ("fail" if strict_live_schema else "warn"), f"/state.build commit is {build.get('git_commit', 'missing')}."))
    checks.append(_result("live.schema_flags", "pass" if flags_ok else ("fail" if strict_live_schema else "warn"), "Build flags confirm retention + audio mix schema are live." if flags_ok else "Build flags do not yet confirm retention + audio mix schema."))
    checks.append(_result("live.voice_queue", "pass" if voice_queue_ok else ("fail" if strict_live_schema else "warn"), "Voice priority queue is available for OBS captions/narration." if voice_queue_ok else "Voice priority queue is missing from /state.presentation."))
    checks.append(_result("live.stream_show_clock", "pass" if show_clock.get("short_room_copy") else ("fail" if strict_live_schema else "warn"), "Stream-info show clock exposes current and next room copy." if show_clock.get("short_room_copy") else "Stream-info show clock is missing current/next room copy."))
    checks.append(_result("live.stream_info", "pass" if "No Real Money" in stream_info.get("title", "") else "fail", "Stream metadata carries no-real-money framing."))

    lowered_overlay = overlay.lower()
    forbidden = [term for term in FORBIDDEN_CALLS_TO_ACTION if term in lowered_overlay]
    checks.append(_result("live.no_wager_cta", "pass" if not forbidden else "fail", "Live overlay has no interactive wagering calls-to-action." if not forbidden else f"Forbidden terms in live overlay: {', '.join(forbidden)}"))

    health_overall = (state.get("health") or {}).get("overall")
    source = (state.get("model_activity") or {}).get("source")
    if source == "ollama":
        checks.append(_result("live.ollama_source", "pass", "Recent live decisions are coming from Ollama."))
    elif strict_ollama:
        checks.append(_result("live.ollama_source", "fail", f"Recent live decision source is {source or 'pending'}, not Ollama."))
    else:
        checks.append(_result("live.ollama_source", "warn", f"Recent live decision source is {source or 'pending'}; fallback is visible but AI entertainment is not fully live yet."))
    checks.append(_result("live.health_overall", "pass" if health_overall in {"normal", "recovered", "notice"} else "warn", f"Public health state is {health_overall!r}."))
    return checks


def check_rainline_feed(base_url, strict_ollama=False, expected_pid=None):
    """Validate the 3D feed contract, not OBS capture or visual/audio quality."""
    base = base_url.rstrip("/")
    try:
        health = _fetch_json(f"{base}/health")
        state = _fetch_json(f"{base}/state")
        if not isinstance(health, dict) or not isinstance(state, dict):
            raise ValueError("Expected JSON objects from /health and /state")
    except (HTTPError, URLError, TimeoutError, ValueError, OSError) as exc:
        return [_result("live.server", "fail", f"Could not read Rainline at {base}: {exc}")]
    build = state.get("build")
    build = build if isinstance(build, dict) else {}
    health_build = health.get("build")
    health_build = health_build if isinstance(health_build, dict) else {}
    players = state.get("players")
    session = state.get("spectator_session")
    model = state.get("model_activity")
    source = model.get("source") if isinstance(model, dict) else None
    try:
        _fetch_text(f"{base}/overlay")
    except HTTPError as exc:
        browser_disabled = exc.code == 404
    except (URLError, TimeoutError, OSError):
        browser_disabled = False
    else:
        browser_disabled = False
    return [
        _result("live.health", "pass" if health.get("status") in {"ok", "warning"} else "fail", "Health endpoint is responding."),
        _result("live.rainline_mode", "pass" if build.get("broadcast_mode") == health_build.get("broadcast_mode") == "rainline_3d" else "fail", "Expected engine started with --broadcast-3d."),
        _result("live.feed_owner", "pass" if expected_pid is None or build.get("feed_owner_pid") == expected_pid == health_build.get("feed_owner_pid") else "fail", "Feed must belong to the engine started by this launcher."),
        _result("live.state_schema", "pass" if state.get("schema_version") == 2 and isinstance(session, str) and session else "fail", "Spectator schema v2 with a reconnect session ID."),
        _result("live.seats", "pass" if isinstance(players, list) and len(players) == 4 else "fail", "Rainline requires four seats."),
        _result("live.browser_off", "pass" if browser_disabled else "fail", "The legacy browser route must return HTTP 404 in 3D mode."),
        _result("live.ollama_source", "pass" if source == "ollama" else ("fail" if strict_ollama else "warn"), f"Recent decisions: {source or 'pending'}."),
    ]


def run_preflight(settings, url=None, strict_ollama=False, strict_live_schema=False, broadcast_3d=False):
    checks = []
    if broadcast_3d:
        project = ROOT / "godot-broadcast" / "project.godot"
        checks.append(_result("rainline.project", "pass" if project.is_file() else "fail", f"Godot project: {project}"))
        checks.append(_result("rainline.obs", "warn", "Feed-only check. Verify video, capture performance and audio in a separate OBS recording."))
        # Settings specific to the browser are deliberately not checked in 3D.
    else:
        checks.extend(check_settings(settings))
        checks.extend(check_static_overlay_source())
    checks.extend(check_paths(settings))
    checks.extend(check_ollama(strict=strict_ollama))
    if url and broadcast_3d:
        checks.extend(check_rainline_feed(url, strict_ollama=strict_ollama))
    elif url:
        checks.extend(check_live_server(url, strict_ollama=strict_ollama, strict_live_schema=strict_live_schema))
    return checks


def print_human(checks):
    order = {"fail": 0, "warn": 1, "pass": 2}
    for check in sorted(checks, key=lambda item: (order.get(item.status, 9), item.name)):
        icon = {"pass": "PASS", "warn": "WARN", "fail": "FAIL"}.get(check.status, check.status.upper())
        print(f"[{icon}] {check.name}: {check.detail}")
    failures = sum(1 for check in checks if check.status == "fail")
    warnings = sum(1 for check in checks if check.status == "warn")
    print(f"\nProduction preflight: {failures} failure(s), {warnings} warning(s), {len(checks)} check(s).")


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description="Check the Rainline 3D feed or legacy OBS browser source")
    parser.add_argument("--broadcast-3d", action="store_true", help="Check the Godot spectator feed, not the browser overlay")
    parser.add_argument("--config", default="config.json", help="Settings file to inspect")
    parser.add_argument("--url", help="Optional running overlay server URL, such as http://127.0.0.1:8765")
    parser.add_argument("--strict-ollama", action="store_true", help="Fail if Ollama models or live Ollama decisions are unavailable")
    parser.add_argument("--strict-live-schema", action="store_true", help="On the legacy path, fail if build, retention, audio mix, voice queue, or show-clock state is missing")
    parser.add_argument("--json", action="store_true", help="Emit machine-readable JSON")
    return parser.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)
    settings = AppSettings.load(args.config)
    checks = run_preflight(settings, url=args.url, strict_ollama=args.strict_ollama, strict_live_schema=args.strict_live_schema, broadcast_3d=args.broadcast_3d)
    if args.json:
        print(json.dumps([asdict(check) for check in checks], indent=2))
    else:
        print_human(checks)
    return 1 if any(check.status == "fail" for check in checks) else 0


if __name__ == "__main__":
    raise SystemExit(main())
