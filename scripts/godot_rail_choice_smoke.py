"""Drive a fixture choice through the real game, feed, and Godot viewer."""
import os, sys, subprocess, time, queue
from pathlib import Path
from threading import Thread
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root))
from game import PokerGame
from settings import default_profiles
from overlay_server import OverlayServer

game = PokerGame(4, profiles=default_profiles(), decision_provider=lambda _: "fold", model_lounge_orders=True, analysis_depth="off")
server = OverlayServer(game, music_enabled=False, voice_cues_enabled=False)
lines = queue.Queue()
def expect(term, timeout=10):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        try:
            line = lines.get(timeout=max(.01, end-time.monotonic()))
        except queue.Empty:
            break
        if "SCRIPT ERROR" in line:
            raise RuntimeError(line)
        if term in line:
            return
    raise RuntimeError("Missing "+term)

try:
    server.start()
    with TemporaryDirectory() as scratch:
        env = dict(os.environ, XDG_CACHE_HOME=scratch, XDG_DATA_HOME=scratch, XDG_CONFIG_HOME=scratch)
        godot = subprocess.Popen(["godot","--headless","--path",str(root/"godot-broadcast"),"--","--live","--audit-feed"],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,env=env,text=True)
        def collect():
            for line in godot.stdout:
                if any(s in line for s in ("FEED ","LOUNGE ","SCRIPT ERROR")):
                    print(line.rstrip(), flush=True)
                    lines.put(line)
        Thread(target=collect,daemon=True).start()
        try:
            expect("hand=0 fresh=true")
            game.play_hand()
            expect("HAND 1   /   SHOWDOWN")
            assert game.run_rail_choice(lambda *_: '{"action":"order_drink"}')
            expect("LOUNGE BEGIN ATLAS  /  Chrome Old Fashioned | ORDERED BY LOCAL AI")
            assert not game.run_rail_choice(lambda *_: '{"action":"order_drink"}')
            game.play_hand()
            assert game.run_rail_choice(lambda *_: None) is False
            expect("HAND 2   /   SHOWDOWN")
            assert game.state_snapshot()["lounge"]["rail_choice"]["source"] == "offline_fallback"
            print("PASS: fixture reply traversed real engine, HTTP feed, and Godot presentation; no model inference was run")
        finally:
            godot.terminate()
            godot.wait(timeout=5)
finally:
    server.close()
    game.close()
