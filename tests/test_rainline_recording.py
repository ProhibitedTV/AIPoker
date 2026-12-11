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
        log = tmp_path / "OBS.txt"
        log.write_text(obs_session(video.resolve(), lag=True), encoding="utf-8-sig")
        assert recording.main([str(video), "--min-seconds", "2", "--obs-log", str(log)]) == 1
        report = json.loads(capsys.readouterr().out)
        assert report["review_needed"] and not report["picture_events"]
        assert report["obs"]["encoding_skips"] == 2
        assert str(tmp_path) not in json.dumps(report)
        log.write_text(obs_session(video.resolve()).replace("output: 90", "output: 180"),
                       encoding="utf-8")
        assert recording.main([str(video), "--min-seconds", "2", "--obs-log", str(log)]) == 1
        assert "OBS output count" in json.loads(capsys.readouterr().out)["issues"][0]


def test_tool_resolution_uses_discovered_absolute_path(tmp_path, monkeypatch):
    tool = tmp_path / "ffprobe.exe"
    monkeypatch.setattr(recording.shutil, "which", lambda name: str(tool) if name == "ffprobe" else None)
    assert recording._tool_on_path("ffprobe") == str(tool.resolve())
    with pytest.raises(ValueError, match="ffmpeg not found on PATH"):
        recording._tool_on_path("ffmpeg")


def obs_session(path, lag=False):
    output = "Output 'simple_file_output': "
    return "\n".join([
        "==== Recording Start ====",
        f"[ffmpeg muxer: 'simple_file_output'] Writing file '{path.as_posix()}'...",
        f"[ffmpeg muxer: 'simple_file_output'] Output of file '{path.as_posix()}' stopped",
        output + "Total frames output: 90",
        output + "Total drawn frames: 90" + (" (93 attempted)" if lag else ""),
        output + "Number of lagged frames due to rendering lag/stalls: 3 (3.2%)" if lag else "",
        "Video stopped, number of skipped frames due to encoding lag: 2/91 (2.2%)" if lag else "",
        "==== Recording Stop ====",
    ])


def test_obs_log_matches_full_path_and_scopes_counters(tmp_path):
    path = tmp_path / "first hand.mkv"
    other = tmp_path / "backup" / path.name
    log = obs_session(other) + "\n" + obs_session(path, lag=True)
    assert recording.obs_counters(log, path) == {
        "frames_output": 90, "render_misses": 3, "encoding_skips": 2}
    assert recording.obs_counters(log, other) == {
        "frames_output": 90, "render_misses": 0, "encoding_skips": 0}


def test_obs_log_rejects_incomplete_ambiguous_or_inconsistent_sessions(tmp_path):
    path = tmp_path / "first hand.mkv"
    log = obs_session(path, lag=True)
    for invalid in ("", log + log, log.split("==== Recording Stop")[0],
                    log.replace("93 attempted", "94 attempted"),
                    log.replace("2/91", "missing"),
                    log.replace("93 attempted", "missing"),
                    log.replace("Total frames output", "Missing")):
        with pytest.raises(ValueError):
            recording.obs_counters(invalid, path)
