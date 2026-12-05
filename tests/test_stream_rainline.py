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


def test_casino_rehearsal_uses_native_games_but_not_personal_settings(tmp_path):
    from pathlib import Path
    from main import build_settings, parse_args

    private = tmp_path / "config.json"
    original = '{"table_size": 6, "starting_chips": 9999, "overlay_host": "0.0.0.0", "rvc_enabled": true}'
    private.write_text(original, encoding="utf-8")
    first = stream_rainline.prepare(tmp_path, "qwen2.5:7b", 30, "godot", casino_rehearsal=True)
    second = stream_rainline.prepare(tmp_path, "qwen2.5:7b", 30, "godot", casino_rehearsal=True)
    opts = start_rainline.parse_args(first)
    assert opts.side_tables and opts.model_lounge_orders
    assert opts.require_ollama and opts.native_audio and opts.rtx and opts.fps == 30
    assert first[1] != second[1] and first[-1] != second[-1]
    assert not opts.recording_telemetry.exists()
    argv = start_rainline.engine_command(opts)
    settings = build_settings(parse_args(argv[2:]))
    assert settings.side_tables_3d and settings.model_lounge_orders and settings.ai_lounge_enabled
    assert settings.table_size == 4 and settings.overlay_host == "127.0.0.1"
    assert settings.starting_chips != 9999
    assert not settings.casino_program_enabled and not settings.casino_bumpers_enabled
    assert not settings.allow_model_table_talk and not settings.rvc_enabled
    assert not settings.voice_clips_enabled and not settings.music_enabled
    paths = [settings.checkpoint_path, settings.hand_history_path, settings.stats_path,
             settings.audio_cache_path, settings.voice_clip_cache_path]
    assert {Path(p).parent for p in paths} == {Path(settings.checkpoint_path).parent}
    assert all(not Path(p).exists() for p in paths)
    assert Path(settings.checkpoint_path).parent.parent == tmp_path / "data"
    assert private.read_text(encoding="utf-8") == original


def test_casino_rehearsal_cannot_be_combined_with_unattended(tmp_path):
    import pytest

    with pytest.raises(SystemExit) as error:
        stream_rainline.main(["--casino-rehearsal", "--unattended"])
    assert error.value.code == 2
    with pytest.raises(ValueError):
        stream_rainline.prepare(tmp_path, "qwen2.5:7b", 30, "godot",
                                casino_rehearsal=True, unattended=True)
    assert not list(tmp_path.iterdir())


def test_casino_rehearsal_refuses_to_launch_without_the_local_model(tmp_path, monkeypatch, capsys):
    from unittest.mock import MagicMock, Mock
    import requests
    import shutil

    monkeypatch.setattr(stream_rainline, "ROOT", tmp_path)
    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr(shutil, "which", lambda _: "godot")
    probe = MagicMock()
    probe.__enter__.return_value.connect_ex.return_value = 1
    monkeypatch.setattr(stream_rainline.socket, "socket", Mock(return_value=probe))
    session = MagicMock()
    session.__enter__.return_value.get.return_value.json.return_value = {"models": []}
    monkeypatch.setattr(requests, "Session", Mock(return_value=session))
    prepare = Mock()
    monkeypatch.setattr(stream_rainline, "prepare", prepare)
    for key in ("OLLAMA_API_URL", "OLLAMA_LIST_URL", "OLLAMA_GENERATE_URL"):
        monkeypatch.setenv(key, "http://unused.invalid")

    assert stream_rainline.main(["--casino-rehearsal"]) == 2
    assert "Model not installed: qwen2.5:7b" in capsys.readouterr().err
    session.__enter__.return_value.get.assert_called_once_with(
        "http://127.0.0.1:11434/api/tags", timeout=5
    )
    prepare.assert_not_called()
    assert not list(tmp_path.iterdir())


def test_qwen_voice_reaches_native_viewer_only_in_private_profile(tmp_path):
    import pytest
    for mode in ({}, {"unattended": True}):
        with pytest.raises(ValueError):
            stream_rainline.prepare(tmp_path, "model", 30, "godot", qwen_voice=True, **mode)
    assert not list(tmp_path.iterdir())
    private = stream_rainline.prepare(tmp_path, "model", 30, "godot",
                                      qwen_voice=True, casino_rehearsal=True)
    options = start_rainline.parse_args(private)
    assert "--qwen-voice" in start_rainline.viewer_command("godot", options)
    assert "--qwen-voice" not in start_rainline.engine_command(options)
