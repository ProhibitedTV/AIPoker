"""Run the real spectator server against Godot without OBS, models or accounts."""
import os
from pathlib import Path
import queue
import re
import subprocess
import sys
import tempfile
from threading import Event, Thread
from time import monotonic, sleep

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from game import PokerGame
from overlay_server import OverlayServer


def passive(context):
    # Keep each genuine engine decision visible for at least one camera dwell.
    sleep(2.85)
    actions = {item["action"] for item in context["legal_actions"]}
    return "check" if "check" in actions else "call"


def main():
    scripted_raise = False
    allow_raise = Event()

    def opening_raise(context):
        nonlocal scripted_raise
        if not scripted_raise:
            raise_action = next((item for item in context["legal_actions"] if item["action"] == "raise"), None)
            if raise_action and raise_action["min_target"] <= 120 <= raise_action["max_target"]:
                scripted_raise = True
                # Wait for the viewer's normal pocket angle before triggering
                # the interrupting wager shot; don't race slower renderers.
                if not allow_raise.wait(15):
                    raise AssertionError("viewer never reached the opening pocket angle")
                return {"action": "raise", "target": 120}
        return passive(context)

    first = PokerGame(4, decision_provider=opening_raise, analysis_depth="off", rng_seed=17)
    second = PokerGame(4, decision_provider=passive, analysis_depth="off", rng_seed=43)
    server = OverlayServer(first, music_enabled=False, voice_cues_enabled=False)
    recovered = OverlayServer(second, music_enabled=False, voice_cues_enabled=False)
    events = queue.Queue()
    with tempfile.TemporaryDirectory() as scratch:
        env = dict(os.environ, XDG_CACHE_HOME=scratch, XDG_DATA_HOME=scratch, XDG_CONFIG_HOME=scratch)
        with subprocess.Popen(
            ["godot", "--headless", "--path", str(ROOT / "godot-broadcast"), "--", "--live", "--audit-feed"],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env,
        ) as godot:
            def read_log():
                for line in godot.stdout:
                    if line.startswith("FEED "):
                        s = line.strip()
                        print(s, flush=True)
                        events.put(s)
                    elif "SCRIPT ERROR" in line:
                        print(line, end="", file=sys.stderr)
                        events.put(line)

            Thread(target=read_log, daemon=True).start()

            def expect(pattern, timeout=13):
                deadline = monotonic() + timeout
                while monotonic() < deadline:
                    try:
                        line = events.get(timeout=max(0.01, deadline - monotonic()))
                    except queue.Empty:
                        break
                    if "SCRIPT ERROR" in line or (line.startswith("FEED ") and not line.endswith("cameras=1")):
                        raise AssertionError(line)
                    if re.search(pattern, line):
                        return
                raise AssertionError(f"Did not observe {pattern}")

            try:
                server.start()
                first_preflop = Thread(target=first.play_pre_flop, daemon=True)
                first_preflop.start()
                expect(r"hand=1 fresh=true .* cue=([0-3]) speaker=\1")
                expect(r"pocket([0-3]) hand=1 fresh=true ranks=2 hud=\[HAND 1   /   PRE-FLOP / POCKET CAM   /   (?:ATLAS|VEGA|NOVA|ECHO)   /   POT [0-9]+\] cue=\1")
                allow_raise.set()
                expect(r"wager hand=1 fresh=true ranks=0 .* chip=[0-3]")
                expect(r"wager hand=1 fresh=true ranks=0 .* splash=5 impacts=(?:[5-9]|[1-9][0-9]+)")
                assert scripted_raise
                expect(r"wide hand=1 fresh=true ranks=0 .* splash=5 ")
                first_flop = Thread(target=first.play_flop, daemon=True)
                # After all four first-round decisions finish, advance the same game.
                first_preflop.join(16)
                assert not first_preflop.is_alive()
                first_flop.start()
                first_flop.join(16)
                assert not first_flop.is_alive()
                expect(r"board hand=1 fresh=true ranks=0 .* splash=0 ")
                first.play_turn()
                first.play_river()
                first.determine_winner()
                amount = first.state_snapshot()["presentation"]["recap"]["amount"]
                assert amount > 0
                expect(rf"showdown hand=1 fresh=true ranks=8 hud=\[HAND 1   /   SHOWDOWN / "
                       rf"(?:[A-Z]+ WINS   /   {amount} CHIPS|[A-Z +]+   /   {amount} TOTAL PAID)\]"
                       r" cue=-1 speaker=-1")
                server.close()
                expect(r"wide hand=1 fresh=false ranks=0 hud=\[FEED PAUSED / TABLE CAM\] cue=-1 speaker=-1 chip=-1 splash=0")
                recovered.start()
                Thread(target=second.play_pre_flop, daemon=True).start()
                expect(r"wide hand=1 fresh=true ranks=0")
                expect(r"pocket([0-3]) hand=1 fresh=true ranks=2 hud=\[HAND 1   /   PRE-FLOP / POCKET CAM   /   (?:ATLAS|VEGA|NOVA|ECHO)   /   POT [0-9]+\] cue=\1")
                print("PASS: real raise and chip splash, one camera, card counts, payout, outage and restart", flush=True)
            finally:
                recovered.close()
                server.close()
                godot.terminate()
                first.close()
                second.close()


if __name__ == "__main__":
    main()
