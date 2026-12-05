from audio import AudioService
from media_assets import (
    DESKTOP_SOUND_EFFECT_EXTENSIONS,
    discover_music_tracks,
    discover_sound_effects,
)
from overlay_server import OverlayServer
from scripts import production_preflight, runtime_doctor
from settings import AppSettings


def test_music_discovery_matches_runtime_and_rejects_non_wav(tmp_path):
    first = tmp_path / "a-track.WAV"
    second = tmp_path / "B-track.wav"
    for path in (first, second, tmp_path / "song.mp3", tmp_path / "song.ogg"):
        path.touch()
    (tmp_path / "directory.wav").mkdir()
    assert discover_music_tracks(tmp_path) == (first, second)
    assert discover_music_tracks(tmp_path / "missing") == ()
    assert discover_music_tracks(first) == ()
    overlay = OverlayServer(None, music_dir=tmp_path)
    assert overlay.music_tracks == (first, second)


def test_sound_effect_formats_and_duplicate_precedence(tmp_path):
    desktop = tmp_path / "card flip.wav"
    browser = tmp_path / "card_flip.MP3"
    for path in (desktop, browser, tmp_path / "ambience.ogg", tmp_path / "card_flip.txt"):
        path.touch()
    (tmp_path / "z-card-flip.wav").mkdir()
    assert discover_sound_effects(tmp_path, DESKTOP_SOUND_EFFECT_EXTENSIONS) == {"card_flip": desktop}
    assert discover_sound_effects(tmp_path) == {"card_flip": browser}
    assert discover_sound_effects(tmp_path / "missing") == {}
    assert discover_sound_effects(browser) == {}
    assert OverlayServer(None, sound_effects_dir=tmp_path).sound_effects == {"card_flip": browser}
    assert AudioService.SOUND_EFFECT_EXTENSIONS == DESKTOP_SOUND_EFFECT_EXTENSIONS


def test_diagnostics_warn_for_unusable_assets_and_pass_for_runtime_cues(tmp_path, monkeypatch):
    music = tmp_path / "music"
    effects = tmp_path / "sound_effects"
    music.mkdir()
    effects.mkdir()
    (music / "track.mp3").touch()
    (effects / "unmapped.wav").touch()
    monkeypatch.setattr(runtime_doctor, "ROOT", tmp_path)
    settings = AppSettings(
        stats_path=str(tmp_path / "leaderboard.json"),
        checkpoint_path=str(tmp_path / "checkpoint.json"),
        hand_history_path=str(tmp_path / "history.jsonl"),
        audio_cache_path=str(tmp_path / "audio"),
        single_instance_lock_path=str(tmp_path / "lock"),
        music_path=str(music),
        sound_effects_path=str(effects),
    )

    def check(expected):
        doctor = {c.name: c.status for c in runtime_doctor.check_assets()}
        preflight = {c.name: c.status for c in production_preflight.check_paths(settings)}
        assert doctor["assets.music"] == doctor["assets.effects"] == expected
        assert preflight["music.assets"] == preflight["sound.assets"] == expected

    check("warn")
    (music / "track.wav").touch()
    (effects / "card_flip.ogg").touch()
    check("pass")
