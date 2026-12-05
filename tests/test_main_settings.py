import pytest

from main import acquire_instance_lock, build_settings, parse_args
from scripts.preview_overlay import apply_health_fixture, parse_args as parse_preview_args
from game import PokerGame
from settings import default_profiles


def test_default_profiles_include_broadcast_avatar_identity():
    profiles = default_profiles()
    assert profiles[0]["id"] == "atlas"
    assert profiles[0]["avatar"] == "chrome_oracle"
    assert profiles[0]["sigil"] == "AX"
    assert profiles[0]["voice"] == "atlas_rvc"
    assert profiles[0]["tagline"]
    assert profiles[0]["nickname"] == "The Auditor"
    assert profiles[0]["archetype"] == "disciplined grinder"
    assert profiles[0]["model_name"] == "Atlas Core"
    assert profiles[0]["attitude"] == "icy patience"
    assert "all_in" in profiles[0]["moment_lines"]
    assert all(
        {"avatar", "sigil", "tagline", "nickname", "archetype", "model_name", "attitude", "reputation", "moment_lines"} <= set(profile)
        for profile in profiles
    )


def test_audio_cli_overrides_are_clamped(tmp_path):
    missing_config = tmp_path / "missing.json"
    settings = build_settings(
        parse_args(["--config", str(missing_config), "--audio-volume", "4", "--mute", "--music-volume", "2"])
    )
    assert settings.audio_volume == 1.0
    assert settings.music_volume == 1.0
    assert not settings.audio_enabled


def test_music_cli_can_disable_and_repoint_playlist(tmp_path):
    music_dir = tmp_path / "casino_music"
    settings = build_settings(
        parse_args(["--config", str(tmp_path / "missing.json"), "--no-music", "--music-path", str(music_dir)])
    )
    assert not settings.music_enabled
    assert settings.music_path == str(music_dir)


def test_headless_cli_enables_obs_only_runner(tmp_path):
    settings = build_settings(
        parse_args(["--config", str(tmp_path / "missing.json"), "--headless", "--single-hand"])
    )
    assert settings.headless
    assert not settings.continuous_play
    assert not settings.audio_enabled


def test_desktop_audio_is_explicit_opt_in_for_headless(tmp_path):
    settings = build_settings(
        parse_args(["--config", str(tmp_path / "missing.json"), "--headless", "--desktop-audio"])
    )
    assert settings.headless
    assert settings.audio_enabled

    muted = build_settings(
        parse_args(["--config", str(tmp_path / "missing.json"), "--headless", "--desktop-audio", "--mute"])
    )
    assert not muted.audio_enabled


def test_broadcast_pacing_cli_overrides_are_milliseconds(tmp_path):
    settings = build_settings(
        parse_args(
            [
                "--config", str(tmp_path / "missing.json"),
                "--action-delay", "1.4",
                "--deal-delay", "0.35",
                "--stage-delay", "4.5",
            ]
        )
    )
    assert settings.action_delay_ms == 1400
    assert settings.deal_delay_ms == 350
    assert settings.stage_delay_ms == 4500


def test_overlay_director_cli_overrides(tmp_path):
    settings = build_settings(
        parse_args(
            [
                "--config", str(tmp_path / "missing.json"),
                "--no-director",
                "--no-overlay-rotation",
                "--overlay-rotation-interval", "12.5",
                "--overlay-narration",
                "--no-showrunner",
                "--no-overlay-voice-cues",
                "--overlay-voice-cooldown", "14",
                "--no-non-reader-mode",
                "--night-city-intensity", "medium",
                "--no-venue-theme",
                "--overlay-recap-duration", "8.25",
                "--overlay-moment-duration", "5.5",
                "--overlay-visual-debug",
            ]
        )
    )
    assert not settings.overlay_director_enabled
    assert not settings.overlay_rotation_enabled
    assert settings.overlay_rotation_interval_ms == 12500
    assert settings.overlay_narration_enabled
    assert not settings.overlay_showrunner_enabled
    assert not settings.overlay_voice_cues_enabled
    assert settings.overlay_voice_cooldown_ms == 14000
    assert not settings.overlay_non_reader_mode
    assert settings.overlay_night_city_intensity == "medium"
    assert not settings.overlay_venue_theme_enabled
    assert settings.overlay_recap_duration_ms == 8250
    assert settings.overlay_moment_duration_ms == 5500
    assert settings.overlay_visual_debug


def test_overlay_engagement_cli_overrides(tmp_path):
    settings = build_settings(
        parse_args(
            [
                "--config", str(tmp_path / "missing.json"),
                "--no-overlay-engagement",
                "--overlay-follow-message", "Follow the AI table",
                "--overlay-chat-prompt", "Pick the next winner",
            ]
        )
    )
    assert not settings.overlay_engagement_enabled
    assert settings.overlay_follow_message == "Follow the AI table"
    assert settings.overlay_chat_prompt == "Pick the next winner"


def test_voice_clip_and_rvc_cli_overrides(tmp_path):
    settings = build_settings(
        parse_args(
            [
                "--config", str(tmp_path / "missing.json"),
                "--no-voice-clips",
                "--voice-tts-backend", "none",
                "--voice-cache-path", str(tmp_path / "voice-cache"),
                "--rvc-enabled",
                "--rvc-command", "python", "infer.py", "{input}", "{output}",
                "--rvc-models-path", str(tmp_path / "rvc"),
                "--rvc-timeout", "11",
                "--rvc-pitch", "2",
            ]
        )
    )
    assert not settings.voice_clips_enabled
    assert settings.voice_tts_backend == "none"
    assert settings.voice_clip_cache_path == str(tmp_path / "voice-cache")
    assert settings.rvc_enabled
    assert settings.rvc_command == ["python", "infer.py", "{input}", "{output}"]
    assert settings.rvc_models_path == str(tmp_path / "rvc")
    assert settings.rvc_timeout_seconds == 11
    assert settings.rvc_pitch == 2


def test_variety_rotation_cli_overrides(tmp_path):
    settings = build_settings(
        parse_args(
            [
                "--config", str(tmp_path / "missing.json"),
                "--no-variety-rotation",
                "--variety-interval-hands", "9",
            ]
        )
    )
    assert not settings.variety_rotation_enabled
    assert settings.variety_rotation_interval_hands == 9


def test_ai_lounge_cli_overrides(tmp_path):
    settings = build_settings(
        parse_args(
            [
                "--config", str(tmp_path / "missing.json"),
                "--no-ai-lounge",
                "--ai-lounge-interval-hands", "7",
            ]
        )
    )
    assert not settings.ai_lounge_enabled
    assert settings.ai_lounge_interval_hands == 7
    assert settings.ai_lounge_max_charge == 100


def test_single_instance_cli_overrides(tmp_path):
    lock_path = tmp_path / "show.pid"
    settings = build_settings(
        parse_args(
            [
                "--config", str(tmp_path / "missing.json"),
                "--allow-multiple",
                "--single-instance-lock", str(lock_path),
            ]
        )
    )
    assert settings.allow_multiple_instances
    assert settings.single_instance_lock_path == str(lock_path)


def test_single_instance_lock_replaces_stale_and_blocks_running_pid(tmp_path):
    lock_path = tmp_path / "aipoker.pid"
    lock = acquire_instance_lock(lock_path, pid=1234, pid_checker=lambda _pid: False)
    assert lock_path.read_text(encoding="utf-8").strip() == "1234"
    lock.release()
    assert not lock_path.exists()

    lock_path.write_text("9999\n", encoding="utf-8")
    with pytest.raises(RuntimeError, match="already appears to be running"):
        acquire_instance_lock(lock_path, pid=1234, pid_checker=lambda _pid: True)


def test_casino_bumper_cli_override(tmp_path):
    settings = build_settings(
        parse_args(["--config", str(tmp_path / "missing.json"), "--no-casino-bumpers"])
    )
    assert not settings.casino_bumpers_enabled
    assert settings.casino_bumper_duration_ms == 6500


def test_casino_program_cli_overrides(tmp_path):
    settings = build_settings(
        parse_args(
            [
                "--config",
                str(tmp_path / "missing.json"),
                "--no-casino-program",
                "--casino-bankroll",
                "7200",
                "--casino-unit",
                "150",
            ]
        )
    )
    assert not settings.casino_program_enabled
    assert settings.casino_program_starting_bankroll == 7200
    assert settings.casino_program_unit == 150
    assert settings.casino_program_blocks


def test_overlay_preview_can_exercise_six_seat_layout():
    assert parse_preview_args(["--players", "6"]).players == 6
    args = parse_preview_args(["--no-director", "--no-variety-rotation", "--no-casino-bumpers", "--visual-debug", "--recap-duration", "8"])
    assert args.no_director
    assert args.no_variety_rotation
    assert args.no_casino_bumpers
    assert args.visual_debug
    assert args.recap_duration == 8


def test_simulation_disclaimer_can_be_disabled_for_private_preview(tmp_path):
    settings = build_settings(
        parse_args(["--config", str(tmp_path / "missing.json"), "--no-simulation-disclaimer"])
    )
    assert not settings.overlay_disclaimer_enabled
    assert parse_preview_args(["--no-simulation-disclaimer"]).no_simulation_disclaimer


def test_preview_health_fixtures_cover_normal_degraded_and_recovery():
    game = PokerGame(2, auto_restore=False)
    for fixture, expected in (
        ("normal", "normal"),
        ("degraded", "degraded"),
        ("recovered", "recovered"),
        ("persistence-warning", "warning"),
        ("audio-muted", "notice"),
    ):
        game.service_health.update({"ollama": "preview", "persistence": "ready", "checkpoint": "standby"})
        game.audio_state["enabled"] = True
        apply_health_fixture(game, fixture)
        assert game.health_snapshot()["overall"] == expected


def test_viewer_pace_is_opt_in(tmp_path):
    config = ["--config", str(tmp_path / "missing.json")]
    assert not build_settings(parse_args(config)).viewer_pace
    assert build_settings(parse_args([*config, "--viewer-pace"])).viewer_pace


def test_3d_launch_supplies_the_four_seat_local_state_feed(tmp_path):
    config = tmp_path / "custom.json"
    config.write_text('{"table_size": 6, "overlay_enabled": false, '
                      '"overlay_host": "0.0.0.0", "overlay_port": 9000}')
    settings = build_settings(parse_args(["--config", str(config), "--broadcast-3d"]))
    assert settings.table_size == 4
    assert settings.headless and settings.continuous_play and settings.viewer_pace
    assert settings.overlay_enabled and settings.overlay_host == "127.0.0.1"
    assert settings.overlay_port == 8765
    assert not settings.casino_program_enabled and not settings.casino_bumpers_enabled
    assert not settings.audio_enabled


@pytest.mark.parametrize("option", [("--no-overlay",), ("--players", "6"), ("--overlay-port", "8080")])
def test_3d_cli_rejects_options_that_break_the_feed(option):
    with pytest.raises(SystemExit) as error:
        parse_args(["--broadcast-3d", *option])
    assert error.value.code == 2


@pytest.mark.parametrize("legacy", [True, False])
def test_3d_feed_can_disable_browser_page_without_disabling_state(legacy):
    import json
    from urllib.error import HTTPError
    from urllib.request import urlopen

    from overlay_server import OverlayServer

    game = PokerGame(4, analysis_depth="off")
    server = OverlayServer(game, port=0, legacy_viewer_enabled=legacy).start()
    try:
        root = server.url.removesuffix("/overlay")
        with urlopen(root + "/state", timeout=3) as response:
            data = json.load(response)
            assert len(data["players"]) == 4 and data["spectator_session"]
        with urlopen(root + "/health", timeout=3) as response:
            assert response.status == 200
        if legacy:
            with urlopen(server.url, timeout=3) as response:
                assert b'AI POKER' in response.read()
        else:
            with pytest.raises(HTTPError) as error:
                urlopen(server.url, timeout=3)
            assert error.value.code == 404
            assert json.load(error.value)["spectator_feed"] == "/state"
    finally:
        server.close()
        game.close()


def test_3d_launch_main_wires_feed_only_server(tmp_path, monkeypatch):
    import json
    import os

    import main as app

    config = tmp_path / "main-test.json"
    config.write_text(json.dumps({
        "stats_path": str(tmp_path / "stats.json"),
        "hand_history_path": str(tmp_path / "hands.jsonl"),
        "checkpoint_path": str(tmp_path / "checkpoint.json"),
        "single_instance_lock_path": str(tmp_path / "lock.pid"),
        "voice_clip_cache_path": str(tmp_path / "voice"),
        "audio_cache_path": str(tmp_path / "audio"),
    }))
    options = {}
    real_overlay = app.OverlayServer

    def ephemeral(game, **kwargs):
        options.update(kwargs)
        kwargs["port"] = 0
        return real_overlay(game, **kwargs)

    monkeypatch.setattr(app, "OverlayServer", ephemeral)
    monkeypatch.setattr(app, "run_headless", lambda game, settings: 0)
    monkeypatch.setattr("ollama_integration.get_available_models", lambda *a, **kw: [])
    owner_file = tmp_path / "owner.pid"
    assert app.main([
        "--config", str(config), "--broadcast-3d", "--no-music", "--no-voice-clips",
        "--rainline-owner-file", str(owner_file),
    ]) == 0
    assert owner_file.read_text(encoding="ascii") == f"{os.getpid()}\n"
    assert options["legacy_viewer_enabled"] is False
    assert options["host"] == "127.0.0.1" and options["port"] == 8765


def test_3d_launch_keeps_the_opt_in_side_room_flags(tmp_path):
    settings = build_settings(parse_args([
        "--config", str(tmp_path / "missing.json"), "--broadcast-3d",
        "--3d-side-tables", "--model-lounge-orders",
    ]))
    assert settings.headless and settings.table_size == 4
    assert settings.side_tables_3d and settings.model_lounge_orders
    assert not settings.casino_program_enabled


def test_reused_live_pid_can_be_reclaimed_but_unknown_identity_blocks(tmp_path):
    import os

    path = tmp_path / "aipoker.pid"
    path.write_text("1412\n", encoding="utf-8")
    os.utime(path, (1000, 1000))
    alive = lambda _pid: True
    for created in (None, 999, 1001):
        with pytest.raises(RuntimeError, match="PID 1412"):
            acquire_instance_lock(path, pid=1234, pid_checker=alive,
                                  creation_checker=lambda _pid: created)
        assert path.read_text().strip() == "1412"
    lock = acquire_instance_lock(path, pid=1234, pid_checker=alive,
                                 creation_checker=lambda _pid: 1100)
    assert path.read_text().strip() == "1234"
    lock.release()
    assert not path.exists()


def test_windows_native_creation_time_for_own_process():
    import os
    import sys
    import time
    from main import _windows_process_created_at

    if sys.platform != "win32":
        pytest.skip("Windows process API")
    created = _windows_process_created_at(os.getpid())
    assert created is not None and 0 < created <= time.time() + 2
    assert _windows_process_created_at(0) is None
