import json
import shutil
import subprocess

import pytest

from scripts import check_rainline_recording as recording


def test_freeze_through_end_and_black_interval():
    log = """[Parsed_freezedetect_1 @ abc] lavfi.freezedetect.freeze_start: 1.25
[Parsed_freezedetect_1 @ abc] lavfi.freezedetect.freeze_end: 4
[Parsed_freezedetect_1 @ abc] lavfi.freezedetect.freeze_start: 8
[Parsed_blackdetect_0 @ abc] black_start:8 black_end:12 black_duration:4"""
    assert recording.picture_events(log, 12) == [
        {"kind": "freeze", "start_s": 1.25, "end_s": 4.0},
        {"kind": "black", "start_s": 8.0, "end_s": 12.0},
        {"kind": "freeze", "start_s": 8.0, "end_s": 12},
    ]


@pytest.mark.skipif(not (shutil.which("ffmpeg") and shutil.which("ffprobe")),
                    reason="local recording review requires FFmpeg")
@pytest.mark.parametrize("source,expected", [("testsrc2", 0), ("color=black", 1)])
def test_decode_recording(tmp_path, capsys, source, expected):
    video = tmp_path / "example clip.mkv"
    separator = ":" if "=" in source else "="
    subprocess.run([recording._tool_on_path("ffmpeg"), "-v", "error", "-f", "lavfi", "-i",
                    f"{source}{separator}size=1920x1080:rate=30:duration=3",
                    "-c:v", "mpeg4", str(video)], check=True)
    assert recording.main([str(video), "--min-seconds", "2"]) == expected
    report = json.loads(capsys.readouterr().out)
    assert report["decoded_frames"] == 90
    assert report["issues"] == []
    if expected:
        assert {item["kind"] for item in report["picture_events"]} == {"black", "freeze"}
    else:
        assert report["picture_events"] == []


def test_tool_resolution_uses_discovered_absolute_path(tmp_path, monkeypatch):
    tool = tmp_path / "ffprobe.exe"
    monkeypatch.setattr(recording.shutil, "which", lambda name: str(tool) if name == "ffprobe" else None)
    assert recording._tool_on_path("ffprobe") == str(tool.resolve())
    with pytest.raises(ValueError, match="ffmpeg not found on PATH"):
        recording._tool_on_path("ffmpeg")
