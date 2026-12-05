"""Exercise the side-table director over the real HTTP feed; optionally use Ollama."""
import argparse
import os
from pathlib import Path
import queue
import subprocess
import sys
from tempfile import TemporaryDirectory
from threading import Thread
from time import monotonic, sleep

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from game import PokerGame
from overlay_server import OverlayServer
from settings import default_profiles
from side_tables import request_choice, run_side_table


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ollama-model", help="Use this local model for in-game choices; the room offer is scripted")
    args = parser.parse_args()
    profiles = default_profiles()[:4]
    for profile in profiles:
        profile["model"] = args.ollama_model or "test-fixture"
    if args.ollama_model:
        profiles[2]["persona"] = "A showman who likes to take one complimentary spin on Orbit."
    game = PokerGame(4, profiles=profiles, rng_seed=19, decision_provider=lambda _: "fold",
                     casino_program_enabled=False, analysis_depth="off")
    server = OverlayServer(game, music_enabled=False, voice_cues_enabled=False)
    out = queue.Queue()

    def expect(fragment, timeout=30):
        limit = monotonic() + timeout
        while monotonic() < limit:
            try:
                line = out.get(timeout=max(0.01, limit - monotonic()))
            except queue.Empty:
                break
            if "SCRIPT ERROR" in line or "cameras=1" not in line:
                raise AssertionError(line)
            if fragment in line:
                return
        raise AssertionError("Missing camera/feed cue: " + fragment)

    def publish(frame):
        with game._lock:
            game.side_table = frame

    actual = set()

    def decision(model, persona, phase, context, allowed):
        if phase == "choose_table":
            return ("blackjack", "baccarat", "slots")[game.hand_number - 1]
        action = request_choice(model, persona, phase, context, allowed) if args.ollama_model else ({"slots":"spin", "table_vote":"move"}.get(phase, allowed[-1]))
        print(f"ROUND CHOICE {phase} {action} ({'live Ollama' if args.ollama_model else 'fixture'})", flush=True)
        if action in allowed and phase != "table_vote":
            actual.add(phase)
        return action

    try:
        server.start()
        with TemporaryDirectory() as scratch:
            env = dict(os.environ, XDG_CACHE_HOME=scratch, XDG_DATA_HOME=scratch, XDG_CONFIG_HOME=scratch)
            with subprocess.Popen(
                ["godot", "--headless", "--path", str(ROOT / "godot-broadcast"), "--", "--live", "--audit-feed"],
                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env,
            ) as godot:
                def pump():
                    for line in godot.stdout:
                        if line.startswith("FEED ") or "SCRIPT ERROR" in line:
                            print(line.rstrip(), flush=True)
                            out.put(line)
                Thread(target=pump, daemon=True).start()
                try:
                    expect("wide hand=0 fresh=true")
                    for i, key in enumerate(("blackjack", "baccarat", "slots"), 1):
                        game.play_hand()
                        chips = [player.chips for player in game.players]
                        assert run_side_table(game, publish, sleep, decision)
                        expect(f"side_{key} hand={i} fresh=true")
                        expect("CHIPS")
                        assert [player.chips for player in game.players] == chips
                    assert actual == {"blackjack", "baccarat", "slots"}
                    print("PASS: all three settled side rounds rendered on one camera; poker stacks unchanged", flush=True)
                finally:
                    godot.terminate()
    finally:
        server.close()
        game.close()


if __name__ == "__main__":
    main()
