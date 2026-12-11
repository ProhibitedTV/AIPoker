"""Verify rail delivery, side game and return to poker through real HTTP/Godot."""
import argparse
from collections import deque
import os
import shutil
import socket
import uuid
import queue
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Event, Thread
from time import monotonic
from types import SimpleNamespace
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from game import PokerGame
from main import run_headless
from overlay_server import OverlayServer
from physical_dice import GodotDiceRoller
from settings import default_profiles
from side_tables import run_side_table
from scripts.summarize_rainline_telemetry import summarize

GAMES = ("slots", "blackjack", "baccarat", "roulette", "liars_dice", "craps", "sic_bo")


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--visible", action="store_true", help="Show the actual 1080p Forward+ window with real audio")
    parser.add_argument("--godot", help="Godot executable, preferably the Windows console variant")
    parser.add_argument("--renderer", choices=("forward_plus", "compatibility"),
                        help="Compare visible Vulkan/Forward+ with OpenGL Compatibility, without OBS")
    parser.add_argument("--first-handoff-only", action="store_true",
                        help="Stop after the first Slots visit and return to Hold’em")
    parser.add_argument("--full-poker", action="store_true", help="Play every betting street in the first hand")
    args = parser.parse_args(argv)
    if args.renderer and not args.visible:
        parser.error("--renderer requires --visible")
    return args


def viewer_args(godot, visible, telemetry, renderer="forward_plus"):
    profile = ["--headless", "--audio-driver", "Dummy"]
    effects = []
    if visible:
        method, driver = ("gl_compatibility", "opengl3") if renderer == "compatibility" else ("forward_plus", "vulkan")
        profile = ["--resolution", "1920x1080", "--rendering-method", method, "--rendering-driver", driver]
        effects = ["--capture-1080p"]
        if renderer == "forward_plus":
            effects.append("--rtx-effects")
    return [godot, *profile, "--max-fps", "30", "--path", str(ROOT / "godot-broadcast"),
            "--", "--live", "--audit-feed", "--native-audio",
            f"--recording-telemetry={telemetry}", *effects]


def audit_text(value):
    """Match both typography in the HUD and plain ASCII in assertions."""
    return value.replace("\u2019", "'").replace("\u2018", "'")


def wait_summary(pending, recent, backend_errors, stale_count, elapsed):
    details = " | ".join(recent) if recent else "no feed events"
    backend = repr(backend_errors[-1]) if backend_errors else "none reported"
    return (f"Did not see {sorted(pending)} after {elapsed:.1f}s; "
            f"stale feed events: {stale_count}; backend error: {backend}; recent: {details}")


def fixture_decision(context, full_poker):
    if full_poker:
        legal = {entry["action"] for entry in context.get("legal_actions", [])}
        for action in ("check", "call"):
            if action in legal:
                return action
    return "fold"


def main(argv=None):
    args = parse_args(argv)
    full_poker = args.full_poker or args.visible
    games = GAMES[:1] if args.first_handoff_only else GAMES
    portable = Path.home() / "Downloads/Godot472/Godot_v4.7.2-stable_win64_console.exe"
    godot = shutil.which(args.godot) if args.godot else (
        str(portable) if args.visible and portable.is_file() else shutil.which("godot") or shutil.which("godot4"))
    if not godot:
        raise SystemExit("Godot not found. Supply --godot with the full executable path.")
    with socket.socket() as probe:
        probe.settimeout(0.25)
        if probe.connect_ex(("127.0.0.1", 8765)) == 0:
            raise SystemExit("Stop the live casino first. No existing feed will be replaced.")
    print("FIXTURE REHEARSAL: scripted decisions, no Ollama calls or live checkpoint writes. Do not present this as autonomous play.", flush=True)
    stop = Event()
    def decision(context):
        if stop.is_set():
            raise KeyboardInterrupt
        return fixture_decision(context, full_poker and game.hand_number == 1)

    game = PokerGame(4, profiles=default_profiles(), rng_seed=19,
                     decision_provider=decision, model_lounge_orders=True,
                     casino_program_enabled=False, analysis_depth="off",
                     action_delay_ms=850 if full_poker else 0,
                     deal_delay_ms=200 if full_poker else 0)
    server = OverlayServer(game, music_enabled=False, voice_cues_enabled=False)
    settings = SimpleNamespace(continuous_play=True, side_tables_3d=True, table_size=4,
                               stage_delay_ms=1400 if full_poker else 0, between_hands_delay_ms=800)
    inbox = queue.Queue()
    issues = []
    contacts = set()
    start_hand = game.play_pre_flop
    offer_rail = game.run_rail_choice

    def bounded_hand():
        if stop.is_set() or game.hand_number == len(games) + 1:
            raise KeyboardInterrupt
        start_hand()

    def rail():
        if game.hand_number > len(games):
            return False
        return offer_rail(lambda *_: '{"action":"order_drink"}')

    def side(game, publish, wait, *, dice_roller=None):
        if game.hand_number > len(games):
            return False
        key = games[game.hand_number - 1]
        opt = {"slots": "spin", "blackjack": "stand", "baccarat": "player", "roulette": "red", "craps": "pass_line", "sic_bo": "big"}
        def decision(_model, _persona, phase, context, _allowed):
            if phase == "choose_table":
                return key
            if phase == "table_vote":
                return "move"
            if phase == "dice_invite":
                return "join"
            if phase == "dice":
                return "call" if context["bid"] else "bid_2_3"
            return opt[key]
        def interruptible_wait(seconds):
            if stop.wait(seconds):
                raise KeyboardInterrupt
        return run_side_table(game, publish, interruptible_wait, decision, dice_roller=GodotDiceRoller(godot))

    def drive():
        try:
            with patch.object(game, "play_pre_flop", bounded_hand), patch.object(game, "run_rail_choice", rail), patch("side_tables.run_side_table", side):
                run_headless(game, settings)
        except KeyboardInterrupt:
            pass
        except Exception as exc:
            issues.append(exc)

    def expect(term, *, forbidden="", timeout=15):
        pending = {audit_text(item) for item in ((term,) if isinstance(term, str) else term)}
        forbidden = audit_text(forbidden)
        started = monotonic()
        deadline = started + timeout
        recent = deque(maxlen=6)
        stale_count = 0
        while monotonic() < deadline:
            try:
                line = inbox.get(timeout=min(0.5,max(0.01, deadline-monotonic())))
            except queue.Empty:
                if proc.poll() is not None:
                    raise RuntimeError(f"Godot closed during rehearsal (exit {proc.returncode})")
                continue
            assert "SCRIPT ERROR" not in line, line
            if line.startswith(("FEED ", "LOUNGE ")):
                recent.append(line.strip())
            if line.startswith("FEED "):
                assert "cameras=1" in line, line
                stale_count += "fresh=false" in line
            comparable = audit_text(line)
            assert not forbidden or forbidden not in comparable, line
            pending = {item for item in pending if item not in comparable}
            if not pending:
                return
        raise AssertionError(wait_summary(pending, recent, issues, stale_count, monotonic() - started))

    try:
        server.start()
        with TemporaryDirectory() as scratch:
            env = dict(os.environ, XDG_CACHE_HOME=scratch, XDG_DATA_HOME=scratch, XDG_CONFIG_HOME=scratch)
            telemetry = Path(scratch) / "viewer-timing.jsonl"
            if args.visible:
                target = ROOT / "artifacts"
                target.mkdir(exist_ok=True)
                telemetry = target / f"rainline-tour-{uuid.uuid4().hex}.jsonl"
                print(f"Telemetry: {telemetry}", flush=True)
            renderer = args.renderer or "forward_plus"
            print(f"Viewer profile: {renderer if args.visible else 'headless'}; OBS managed separately", flush=True)
            proc = subprocess.Popen(
                viewer_args(godot, args.visible, telemetry, renderer),
                text=True, encoding="utf-8", errors="replace", stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env,
            )

            def read():
                for line in proc.stdout:
                    if line.startswith("FOLEY STEP "):
                        _, _, actor, side = line.strip().split()
                        contacts.add((actor.lower(), int(side)))
                    if line.startswith(("RAINLINE AUDIO:", "FOLEY ACTION ", "Vulkan ", "OpenGL ", "RAINLINE BAKE", "RAINLINE RENDER")):
                        print(line.rstrip(), flush=True)
                    if line.startswith(("FEED ", "LOUNGE ")) or "SCRIPT ERROR" in line:
                        print(line.rstrip(), flush=True)
                        inbox.put(line)

            Thread(target=read, daemon=True).start()
            worker = None
            try:
                expect("wide hand=0 fresh=true", timeout=60 if args.visible else 15)
                worker = Thread(target=drive)
                worker.start()
                if full_poker:
                    for street in ("PRE-FLOP", "FLOP", "TURN", "RIVER"):
                        expect("hud=[HAND 1   /   " + street + " / ", timeout=45)
                for hand, key in enumerate(games, 1):
                    if full_poker and hand == 1:
                        # Both may arrive in either order during the same poll.
                        expect({"hud=[HAND 1   /   SHOWDOWN / ", "LOUNGE BEGIN "}, forbidden=f"side_{key} hand={hand}", timeout=50)
                        print("PASS: all five Hold’em phases observed", flush=True)
                    else:
                        expect("LOUNGE BEGIN ", forbidden=f"side_{key} hand={hand}", timeout=50 if full_poker else 32)
                    expect("LOUNGE CLEAR", forbidden=f"side_{key} hand={hand}")
                    expect("4 / 4 FOR THE MOVE   /   APPROVED")
                    if hand <= 4:
                        expect(f"orbit_walk hand={hand} fresh=true ranks=0", forbidden="AI CHOSE TO SPIN")
                    if key == "slots":
                        expect("orbit_control hand=1 fresh=true ranks=0", timeout=32)
                        # The activation shot is not a result or a spin reveal.
                    expect(f"side_{key} hand={hand} fresh=true", timeout=32 if hand <= 4 else 15)
                    if key in ("craps", "sic_bo"):
                        expect("PHYSICAL DICE IN MOTION")
                    expect(" WINS / " if key == "liars_dice" else " CHIPS]", timeout=65 if key == "craps" else 15)
                    if hand <= 4:
                        expect("RETURNING TO HOLD’EM")
                expect(f"hand={len(games) + 1} fresh=true", forbidden=f"side_liars_dice hand={len(games) + 1}", timeout=30 if full_poker else 15)
                worker.join(7)
                assert not worker.is_alive() and not issues, issues
                actors = ("atlas",) if args.first_handoff_only else ("atlas", "vega", "nova", "echo")
                assert contacts == {(actor, side) for actor in actors for side in (-1, 1)}, contacts
                print(f"PASS: {', '.join(actors)} emitted alternating spatial contact cues"
                      + (" (real audio output requested)" if args.visible else " (dummy audio driver)"))
                print(f"PASS: {len(games)} voted Godot handoff(s), one camera, resumed poker; decisions were fixtures")
            finally:
                stop.set()
                if proc.poll() is None:
                    proc.terminate()
                    proc.wait(timeout=5)
                if worker is not None:
                    worker.join(10)
            report = summarize(telemetry, min_seconds=20)
            assert report["duration_sufficient"] and report["target_fps"] == 30, report
            assert report["camera_frames"].get("orbit_walk", 0) > 0, report
            assert report["camera_frames"].get("orbit_control", 0) > 0, report
            assert all(report["camera_frames"].get(f"side_{key}", 0) > 0 for key in games), report
            print(f"PASS: actual live telemetry file parsed; {len(games)} side-game camera(s) observed", flush=True)
    finally:
        server.close()
        game.close()


if __name__ == "__main__":
    main()
