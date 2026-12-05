from http.client import HTTPConnection
from http.server import HTTPServer
from io import BytesIO
import json
from threading import Thread
import wave

from scripts.rainline_qwen_voice import make_handler, VOICES


def test_qwen_wire_contract_and_failure_isolation():
    observed = []
    wav = BytesIO()
    with wave.open(wav, "wb") as output:
        output.setparams((1, 2, 24000, 0, "NONE", "not compressed"))
        output.writeframes(b"\0\0" * 12000)

    def synth(seat, line):
        observed.append((VOICES[seat], line))
        if line == "Unavailable":
            raise RuntimeError
        return wav.getvalue()

    with HTTPServer(("127.0.0.1", 0), make_handler(synth)) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        def request(payload, origin=None, content_type="application/json", path="/v1/rainline/line"):
            conn = HTTPConnection("127.0.0.1", server.server_port, timeout=2)
            try:
                headers = {"Content-Type": content_type}
                if origin:
                    headers["Origin"] = origin
                conn.request("POST", path, json.dumps(payload), headers)
                result = conn.getresponse()
                return result.status, result.getheader("Content-Type"), result.read()
            finally:
                conn.close()
        try:
            sample = {"seat": 2, "line": "Even the rain has a tell."}
            assert request(sample) == (200, "audio/wav", wav.getvalue())
            assert request(sample, origin="http://unrelated.test")[0] == 415
            assert request(sample, content_type="text/plain")[0] == 415
            assert request({**sample, "seat": True})[0] == 400
            assert request({**sample, "line": "x" * 101})[0] == 400
            assert request({**sample, "line": "Unavailable"})[0] == 503
            assert request(sample)[0] == 200
            assert observed == [("Aiden", sample["line"]), ("Aiden", "Unavailable"), ("Aiden", sample["line"])]
        finally:
            server.shutdown()
            thread.join()


def test_native_godot_drops_late_and_canceled_audio(tmp_path):
    from pathlib import Path
    import os
    import shutil
    import subprocess
    from time import sleep

    import pytest

    godot = shutil.which("godot") or shutil.which("godot4")
    if not godot:
        pytest.skip("Godot is required to exercise native voice playback")
    root = Path(__file__).resolve().parents[1]
    received = []

    def sample(seat, line):
        received.append((seat, line))
        if line == "Late":
            sleep(1.9)
        elif line == "Canceled":
            sleep(0.3)
        out = BytesIO()
        with wave.open(out, "wb") as wav:
            wav.setparams((1, 2, 24000, 0, "NONE", ""))
            wav.writeframes(b"\0\0" * 12000)
        return out.getvalue()

    with HTTPServer(("127.0.0.1", 0), make_handler(sample)) as server:
        thread = Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            outcome = subprocess.run(
                [godot, "--headless", "--path", str(root / "godot-broadcast"),
                 "--script", str(root / "tests/rainline_qwen_native.gd"), "--", str(server.server_port)],
                text=True, capture_output=True, timeout=15, check=True,
                env={**os.environ, **dict.fromkeys(("XDG_CACHE_HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME"), str(tmp_path))},
            )
            assert outcome.stdout.count("RAINLINE QWEN VOICE: cue started") == 1
            assert "QWEN VOICE SMOKE PASS" in outcome.stdout
            assert received == [(1, "Fast"), (3, "Late"), (0, "Canceled")]
        finally:
            server.shutdown()
            thread.join()
