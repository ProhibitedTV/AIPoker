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


def test_unattended_profile_isolated_and_holdem_only(tmp_path):
    from main import build_settings, parse_args
    (tmp_path / "config.json").write_text(
        '{"table_size": 6, "overlay_host": "0.0.0.0", "rvc_enabled": true,'
        ' "checkpoint_path": "personal-checkpoint.json", "music_path": "personal"}'
    )
    launch = stream_rainline.prepare(tmp_path, "qwen2.5:7b", 30, "godot", unattended=True)
    launcher_args = start_rainline.parse_args(launch)
    assert not launcher_args.side_tables and not launcher_args.model_lounge_orders
    assert launcher_args.require_ollama and launcher_args.native_audio
    settings = build_settings(parse_args(["--config", launch[1], "--broadcast-3d"]))
    assert settings.table_size == 4 and settings.overlay_host == "127.0.0.1"
    assert all(p["model"] == "qwen2.5:7b" for p in settings.player_profiles)
    assert not settings.casino_program_enabled and not settings.ai_lounge_enabled
    assert not settings.allow_model_table_talk and not settings.rvc_enabled
    assert not settings.voice_clips_enabled and not settings.music_enabled
    from pathlib import Path
    assert Path(settings.checkpoint_path).parent == Path(settings.hand_history_path).parent
    assert str(tmp_path) in settings.checkpoint_path


def test_authored_only_mode_keeps_model_gameplay_but_never_publishes_model_line():
    from game import PokerGame

    def decision(_):
        return {"action": "fold", "table_talk": "PRIVATE MODEL TEXT",
                "_model_status": "online", "_model": "qwen2.5:7b"}

    for allow in (True, False):
        game = PokerGame(decision_provider=decision, allow_model_table_talk=allow,
                         auto_restore=False, rng_seed=18)
        game.play_hand()
        events = game.events_since()
        assert any(event["type"] == "action" for event in events)
        assert game.state_snapshot()["model_activity"]["ollama_decisions"] > 0
        assert ("PRIVATE MODEL TEXT" in json.dumps(events)) == allow
        if not allow:
            assert "PRIVATE MODEL TEXT" not in json.dumps(game.state_snapshot())
