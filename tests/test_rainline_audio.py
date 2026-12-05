import array
import json
import math
import shutil
import sys
import wave

import pytest
from scripts import rainline_audio as audio


def test_master_and_explicit_approval(tmp_path):
    if not shutil.which("ffmpeg"):
        pytest.skip("ffmpeg unavailable")
    raw = tmp_path/"raw.wav"
    values = array.array("h", (round(7000*math.sin(i*0.041)) for i in range(24000)))
    if sys.byteorder != "little":
        values.byteswap()
    with wave.open(str(raw), "wb") as f:
        f.setparams((1,2,48000,0,"NONE","not compressed"))
        f.writeframes(values.tobytes())
    candidates = tmp_path/"candidates"
    candidates.mkdir()
    wav = candidates/"card.wav"
    metrics = audio.master(raw,wav,"card")
    assert metrics["channels"] == 1 and metrics["seconds"] <= .55
    assert metrics["peak"] <= 23200
    record = {"id":"card","sha256":audio.digest(wav),"metrics":metrics,"provenance":{"model":"test fixture"}}
    (candidates/"card.json").write_text(json.dumps(record))
    bank = tmp_path/"bank"
    args = ["approve","--candidates",str(candidates),"--bank",str(bank),"--id","card"]
    with pytest.raises(ValueError,match="listening review"):
        audio.main(args)
    audio.main(args+["--listened","--rights-checked"])
    manifest = json.loads((bank/"bank.json").read_text())
    assert manifest["reviewed"] and manifest["rights_checked"]
    assert audio.digest(bank/"card.wav") == record["sha256"]
    with pytest.raises(FileExistsError):
        audio.main(args+["--listened","--rights-checked"])
    wav.write_bytes(b"tampered")
    with pytest.raises(ValueError,match="verification failed"):
        audio.main(args+["--listened","--rights-checked","--bank",str(tmp_path/"bad")])
    assert not (tmp_path/"bad").exists()


def test_plan_has_every_runtime_cue(capsys):
    audio.main(["plan"])
    assert set(audio.CUES) == {"bed","air","motor","card","dice","machine","step_left","step_right","chips","check","fold","music"}
    assert "chips" in capsys.readouterr().out


@pytest.mark.parametrize("row", ["512, 51.50", "512.25, 51.50", "0, 48"])
def test_gpu_idle_accepts_fractional_wsl_telemetry(monkeypatch,row):
    monkeypatch.setattr(audio.subprocess,"check_output",lambda *a,**kw: row+"\n")
    audio.gpu_idle(1800)


@pytest.mark.parametrize("row", ["1801, 51.50", "512, 80.00", "NaN, 51", "512, N/A", "-1, 51", "512, 0"])
def test_gpu_idle_rejects_unsafe_or_unavailable_telemetry(monkeypatch,row):
    monkeypatch.setattr(audio.subprocess,"check_output",lambda *a,**kw: row+"\n")
    with pytest.raises(RuntimeError):
        audio.gpu_idle(1800)


def test_shipped_bank_matches_approved_manifest():
    bank = audio.ROOT / "godot-broadcast/audio-local"
    manifest = json.loads((bank/"bank.json").read_text(encoding="utf-8"))
    assert manifest["schema"] == 1
    assert manifest["reviewed"] is True and manifest["rights_checked"] is True
    assert set(manifest["assets"]) == set(audio.CUES)
    assert {p.stem for p in bank.glob("*.wav")} == set(audio.CUES)
    for ident, record in manifest["assets"].items():
        path = bank / (ident + ".wav")
        assert record["id"] == ident
        assert audio.digest(path) == record["sha256"], ident
        assert audio.inspect_wav(path, ident) == record["metrics"], ident
        assert record["provenance"]["model"]
