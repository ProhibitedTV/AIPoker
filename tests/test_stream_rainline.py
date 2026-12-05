import json
from scripts import stream_rainline, start_rainline


def test_stream_launch_preserves_original_config_and_uses_unique_paths(tmp_path):
    original = tmp_path / "config.json"
    original.write_text('{"starting_chips": 5432, "allow_multiple_instances": true}')
    a = stream_rainline.prepare(tmp_path, "qwen2.5:7b", 30, "godot")
    b = stream_rainline.prepare(tmp_path, "qwen2.5:7b", 60, "godot")
    assert a[1] != b[1] and a[-1] != b[-1]
    assert original.read_text() == '{"starting_chips": 5432, "allow_multiple_instances": true}'
    config = json.loads(open(a[1], encoding="utf-8").read())
    assert config["starting_chips"] == 5432
    assert not config["allow_multiple_instances"]
    assert [p["id"] for p in config["player_profiles"]] == ["atlas", "vega", "nova", "echo"]
    assert all(p["model"] == "qwen2.5:7b" for p in config["player_profiles"])
    parsed = start_rainline.parse_args(a)
    assert parsed.require_ollama and parsed.native_audio and parsed.rtx
    assert parsed.side_tables and parsed.model_lounge_orders and parsed.fps == 30
    assert not parsed.recording_telemetry.exists()


def test_strict_startup_requires_live_decision(monkeypatch):
    from types import SimpleNamespace
    from unittest.mock import Mock
    probe = Mock(side_effect=[[SimpleNamespace(status="fail", detail="Ollama pending")], [SimpleNamespace(status="pass")]])
    monkeypatch.setattr(start_rainline, "check_rainline_feed", probe)
    monkeypatch.setattr(start_rainline.time, "sleep", lambda _: None)
    engine = Mock(pid=1234)
    engine.poll.return_value = None
    assert start_rainline.wait_for_engine(engine, timeout=5, strict_ollama=True)[0].status == "pass"
    assert probe.call_count == 2
    assert probe.call_args.kwargs == {"expected_pid": 1234, "strict_ollama": True}
