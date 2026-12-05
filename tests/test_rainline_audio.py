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
