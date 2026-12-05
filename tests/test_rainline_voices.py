import json
import wave
import array
import math
import sys

import pytest
from scripts import rainline_voices as voice


def test_plan_tracks_canonical_caption_text():
    plan=voice.plan()
    assert len(plan["cast"])==4
    assert len(plan["lines"])==16
    assert len({r["id"] for r in plan["lines"]})==16


def test_voice_approval_requires_human_attestation(tmp_path):
    with pytest.raises(ValueError,match="listening"):
        voice.main(["approve","--bank",str(tmp_path/"bank")])
    assert not (tmp_path/"bank").exists()


def test_pcm_rejects_audio_that_exceeds_caption_window(tmp_path):
    wav=tmp_path/"long.wav"
    values=array.array("h",(round(2000*math.sin(i*.04)) for i in range(voice.RATE*4)))
    if sys.byteorder!="little":
        values.byteswap()
    with wave.open(str(wav),"wb") as f:
        f.setparams((1,2,voice.RATE,0,"NONE","not compressed"))
        f.writeframes(values.tobytes())
    with pytest.raises(ValueError,match="regenerate"):
        voice.pcm(wav,3)
    assert voice.pcm(wav,15)[1]["frames"]==voice.RATE*4
