import json

import pytest

from scripts import summarize_rainline_telemetry as telemetry


def write(path, *rows):
    path.write_text("\n".join(json.dumps(row) for row in rows) + "\n", encoding="utf-8")


def test_weighted_fps_and_stalls(tmp_path):
    path = tmp_path / "run.jsonl"
    header = {"type": "header", "schema": 1, "target_fps": 30}
    first = {"type": "sample", "elapsed_us": 1000000, "frames": 30,
             "slow_frames": 1, "max_frame_us": 70000, "stale_frames": 0,
             "stale_us": 0, "shots": {"wide": 30}}
    second = dict(first, elapsed_us=2000000, frames=20, slow_frames=4,
                  max_frame_us=300000, stale_frames=10, stale_us=900000,
                  shots={"side_slots": 20})
    write(path, header, first, second)
    report = telemetry.summarize(path, min_seconds=3)
    assert report["duration_sufficient"]
    assert report["process_fps"] == 16.667
    assert report["slow_frame_percent"] == 10
    assert report["worst_frame_ms"] == 300
    assert report["stale_seconds"] == 0.9
    assert report["camera_frames"] == {"side_slots": 20, "wide": 30}
    assert not telemetry.summarize(path)["duration_sufficient"]


def test_incomplete_or_inconsistent_records_rejected(tmp_path):
    path = tmp_path / "run.jsonl"
    write(path, {"type": "header", "schema": 1, "target_fps": 30},
          {"type": "sample", "elapsed_us": 1000000, "frames": 30,
           "slow_frames": 0, "max_frame_us": 33333, "stale_frames": 0,
           "stale_us": 0, "shots": {"wide": 29}})
    with pytest.raises(ValueError):
        telemetry.summarize(path)
    path.write_text('{"type":"header","schema":1,"target_fps":30}\n{"type":', encoding="utf-8")
    with pytest.raises(ValueError):
        telemetry.summarize(path)


def test_pacing_gate_keeps_original_offsets_and_excludes_whole_warmup(tmp_path, capsys):
    path = tmp_path / "run.jsonl"
    header = {"type": "header", "schema": 1, "target_fps": 30, "renderer": "forward_plus"}
    row = {"type": "sample", "elapsed_us": 1000000, "frames": 16, "slow_frames": 1,
           "max_frame_us": 500000, "stale_frames": 0, "stale_us": 0, "shots": {"wide": 16}}
    write(path, header, dict(row, elapsed_us=1500000, max_frame_us=1000000), row,
          dict(row, max_frame_us=500001, shots={"orbit_walk": 16}))
    args = [str(path), "--warmup-seconds", "1", "--min-seconds", "2"]
    assert telemetry.main(args + ["--max-frame-ms", "500"]) == 1
    report = json.loads(capsys.readouterr().out)
    assert report["excluded_seconds"] == 1.5 and report["seconds"] == 2
    assert report["renderer"] == "forward_plus"
    assert report["over_limit_samples"] == [
        {"sample_start_s": 2.5, "sample_end_s": 3.5, "worst_frame_ms": 500.001,
         "shots": ["orbit_walk"]}]
    assert telemetry.main(args + ["--max-frame-ms", "501"]) == 0
    assert telemetry.main([str(path), "--warmup-seconds", "1", "--min-seconds", "3"]) == 1
