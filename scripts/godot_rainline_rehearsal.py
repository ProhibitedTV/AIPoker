"""Verify rail delivery, side game and return to poker through real HTTP/Godot."""
import os
import queue
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread
from time import monotonic
from types import SimpleNamespace
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from game import PokerGame
from main import run_headless
from overlay_server import OverlayServer
from settings import default_profiles
from side_tables import run_side_table
from scripts.summarize_rainline_telemetry import summarize

GAMES = ("slots", "blackjack", "baccarat", "roulette", "liars_dice", "craps", "sic_bo")


def main():
    game = PokerGame(4, profiles=default_profiles(), rng_seed=19,
                     decision_provider=lambda _: "fold", model_lounge_orders=True,
                     casino_program_enabled=False, analysis_depth="off")
    server = OverlayServer(game, music_enabled=False, voice_cues_enabled=False)
    settings = SimpleNamespace(continuous_play=True, side_tables_3d=True, table_size=4,
                               stage_delay_ms=0, between_hands_delay_ms=800)
    inbox = queue.Queue()
    issues = []
    contacts = set()
    start_hand = game.play_pre_flop
    offer_rail = game.run_rail_choice

    def bounded_hand():
        if game.hand_number == len(GAMES) + 1:
            raise KeyboardInterrupt
        start_hand()

    def rail():
        if game.hand_number > len(GAMES):
            return False
        return offer_rail(lambda *_: '{"action":"order_drink"}')

    def side(game, publish, wait):
        if game.hand_number > len(GAMES):
            return False
        key = GAMES[game.hand_number - 1]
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
        return run_side_table(game, publish, wait, decision)

    def drive():
        try:
            with patch.object(game, "play_pre_flop", bounded_hand), patch.object(game, "run_rail_choice", rail), patch("side_tables.run_side_table", side):
                run_headless(game, settings)
        except KeyboardInterrupt:
            pass
        except Exception as exc:
            issues.append(exc)

    def expect(term, *, forbidden="", timeout=15):
        deadline = monotonic() + timeout
        while monotonic() < deadline:
            line = inbox.get(timeout=max(0.01, deadline - monotonic()))
            assert "SCRIPT ERROR" not in line, line
            if line.startswith("FEED "):
                assert "cameras=1" in line, line
            assert not forbidden or forbidden not in line, line
            if term in line:
                return
        raise AssertionError(f"Did not see {term}")

    try:
        server.start()
        with TemporaryDirectory() as scratch:
            env = dict(os.environ, XDG_CACHE_HOME=scratch, XDG_DATA_HOME=scratch, XDG_CONFIG_HOME=scratch)
            telemetry = Path(scratch) / "viewer-timing.jsonl"
            proc = subprocess.Popen(
                ["godot", "--headless", "--audio-driver", "Dummy", "--max-fps", "30", "--path", str(ROOT / "godot-broadcast"), "--", "--live", "--audit-feed", "--native-audio", f"--recording-telemetry={telemetry}"],
                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env,
            )

            def read():
                for line in proc.stdout:
                    if line.startswith("FOLEY STEP "):
                        _, _, actor, side = line.strip().split()
                        contacts.add((actor.lower(), int(side)))
                    if line.startswith(("FEED ", "LOUNGE ")) or "SCRIPT ERROR" in line:
                        print(line.rstrip(), flush=True)
                        inbox.put(line)

            Thread(target=read, daemon=True).start()
            try:
                expect("wide hand=0 fresh=true")
                worker = Thread(target=drive)
                worker.start()
                for hand, key in enumerate(GAMES, 1):
                    expect("LOUNGE BEGIN ", forbidden=f"side_{key} hand={hand}", timeout=32)
                    expect("LOUNGE CLEAR", forbidden=f"side_{key} hand={hand}")
                    expect("4 / 4 FOR THE MOVE   /   APPROVED")
                    if hand <= 4:
                        expect(f"orbit_walk hand={hand} fresh=true ranks=0", forbidden="AI CHOSE TO SPIN")
                    if key == "slots":
                        expect("orbit_control hand=1 fresh=true ranks=0", timeout=32)
                        # The activation shot is not a result or a spin reveal.
                    expect(f"side_{key} hand={hand} fresh=true", timeout=32 if hand <= 4 else 15)
                    expect(" WINS / " if key == "liars_dice" else " CHIPS]", timeout=35 if key == "craps" else 15)
                    if hand <= 4:
                        expect("RETURNING TO HOLD’EM")
                expect(f"hand={len(GAMES) + 1} fresh=true", forbidden=f"side_liars_dice hand={len(GAMES) + 1}")
                worker.join(7)
                assert not worker.is_alive() and not issues, issues
                assert contacts == {(actor, side) for actor in ("atlas", "vega", "nova", "echo") for side in (-1, 1)}, contacts
                print("PASS: all four walking actors emitted alternating spatial contact cues (dummy audio driver)")
                print("PASS: seven voted Godot handoffs, all four characters out and back, one camera, resumed poker; decisions were fixtures")
            finally:
                proc.terminate()
                proc.wait(timeout=5)
            report = summarize(telemetry, min_seconds=20)
            assert report["duration_sufficient"] and report["target_fps"] == 30, report
            assert report["camera_frames"].get("orbit_walk", 0) > 0, report
            assert report["camera_frames"].get("orbit_control", 0) > 0, report
            assert all(report["camera_frames"].get(f"side_{key}", 0) > 0 for key in GAMES), report
            print("PASS: actual live telemetry file parsed; all seven game cameras observed", flush=True)
    finally:
        server.close()
        game.close()


if __name__ == "__main__":
    main()
