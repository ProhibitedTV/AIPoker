from pathlib import Path

from game import PokerGame
from overlay_server import OverlayServer
from scripts import runtime_doctor


def statuses(checks):
    return {check.name: check.status for check in checks}


def test_runtime_doctor_assets_reports_music_and_effects(tmp_path, monkeypatch):
    monkeypatch.setattr(runtime_doctor, "ROOT", Path(tmp_path))
    music = tmp_path / "music"
    effects = tmp_path / "sound_effects"
    music.mkdir()
    effects.mkdir()
    (music / "bed.wav").write_bytes(b"RIFF")
    (effects / "card_flip.mp3").write_bytes(b"ID3")

    checks = runtime_doctor.check_assets()
    by_name = statuses(checks)

    assert by_name["assets.music"] == "pass"
    assert by_name["assets.effects"] == "pass"


def test_runtime_doctor_live_schema_detects_current_build_state():
    game = PokerGame(2, auto_restore=False)
    server = OverlayServer(game, port=0).start()
    try:
        checks = runtime_doctor.check_live_schema(f"http://127.0.0.1:{server.port}", strict=True)
    finally:
        server.close()

    by_name = statuses(checks)
    assert by_name["live.health"] == "pass"
    assert by_name["live.build"] == "pass"
    assert by_name["live.schema.presentation_retention"] == "pass"
    assert by_name["live.schema.audio_mix_status"] == "pass"
    assert by_name["live.schema.build_flags"] == "pass"
