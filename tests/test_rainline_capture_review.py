import struct
from pathlib import Path
from types import SimpleNamespace

import pytest

from scripts import rainline_capture_review as review


def png_header(width=1920, height=1080):
    # Structural fixture only; not a rendered image or visual acceptance.
    return (b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR" +
            struct.pack(">II", width, height) + b"\x00" * 13 +
            b"\x00\x00\x00\x00IEND\xaeB\x60\x82")


def fake_capture(monkeypatch, payload, stderr="", returncode=0, markers=""):
    def run(command, **kwargs):
        arg = next(arg for arg in command if arg.startswith("--capture="))
        angle, filename = arg.removeprefix("--capture=").split(":", 1)
        if payload is not None:
            Path(filename).write_bytes(payload)
        return SimpleNamespace(returncode=returncode, stderr=stderr,
                               stdout=f"{markers}CAPTURE {angle} 1920x1080 error=0\n")
    monkeypatch.setattr(review.subprocess, "run", run)


def test_side_games_suite_covers_every_game_and_reveal_variant():
    shots = review.plan("side-games")
    assert {s[1] for s in shots} == {"side_blackjack", "side_baccarat", "side_slots", "side_liars_dice", "side_roulette", "side_craps", "side_sic_bo"}
    assert {flag for _, _, flags in shots for flag in flags} == {
        "--blackjack-reveal", "--baccarat-third", "--dice-call", "--orbit-lock", "--orbit-spin", "--roulette-spin", "--dice-pit-roll"}
    names = [s[0] for s in review.plan("all", extras=True)]
    assert len(names) == len(set(names))
    assert {"wide", "board", "showdown", "pocket3", "servicewide", "casino", "dice-call"} <= set(names)
    assert tuple(s[0] for s in review.plan("classic")) == review.SHOTS


def test_capture_records_fresh_frame_and_variant(monkeypatch, tmp_path):
    fake_capture(monkeypatch, png_header())
    shot = next(s for s in review.SIDE_GAMES if s[0] == "dice-call")
    item = review.capture("godot", tmp_path, tmp_path, shot)
    assert item["flags"] == ["--dice-call"] and item["angle"] == "side_liars_dice"
    assert item["width"] == 1920 and item["height"] == 1080
    assert item["sha256"] == review.png_evidence(tmp_path / "dice-call.png")["sha256"]


@pytest.mark.parametrize("payload,stderr", [(None, ""), (png_header(1280,720), ""),
                                            (png_header()[:-12], ""), (png_header(), "SCRIPT ERROR: broken")])
def test_failed_capture_cannot_reuse_previous_frame(monkeypatch, tmp_path, payload, stderr):
    old = tmp_path / "wide.png"
    old.write_bytes(b"previous capture")
    fake_capture(monkeypatch, payload, stderr)
    with pytest.raises(RuntimeError):
        review.capture("godot", tmp_path, tmp_path, ("wide", "wide", ()))
    assert old.read_bytes() == b"previous capture"


def test_venue_suite_contains_distinct_rooms():
    assert {s[1] for s in review.plan("venue")} == {"venue_concourse", "venue_pit", "venue_arcade", "venue_ghost", "orbit_walk", "orbit_control"}
    assert set(review.plan("venue")) <= set(review.plan("all"))


def test_rtx_capture_rejects_silent_renderer_fallback(monkeypatch, tmp_path):
    fake_capture(monkeypatch, png_header())
    with pytest.raises(RuntimeError, match="cinematic profile did not activate"):
        review.capture("godot", tmp_path, tmp_path, review.plan("lighting")[0], rtx=True)


def test_masterplan_captures_all_reserved_rooms_and_the_spine():
    angles = review.plan("masterplan")
    assert {a[1] for a in angles} == {f"plan_{key}" for key in
                                      ("spine", "salon", "switchyard", "vault", "house", "court")}
    assert all(name == camera and not variants for name, camera, variants in angles)


def test_curated_gallery_shows_the_arrival_and_five_reserved_rooms():
    plan = review.plan("collection")
    assert {camera for _, camera, _ in plan} == {
        "art_hall", "art_salon", "art_switchyard", "art_vault", "art_house", "art_court",
    }
    assert all(name == camera and not variants for name, camera, variants in plan)


@pytest.mark.parametrize("bake_active", [False, True])
def test_rtx_native_review_checks_bundled_bake(monkeypatch, tmp_path, bake_active):
    markers = "RAINLINE RENDER: Forward+ cinematic effects active\n"
    if bake_active:
        markers += "RAINLINE BAKE ACTIVE: 56 mapped static receivers\n"
    fake_capture(monkeypatch, png_header(), markers=markers)
    shot = next(s for s in review.plan("lighting") if s[0] == "plan_spine")
    if bake_active:
        assert review.capture("godot", tmp_path, tmp_path, shot, rtx=True)["angle"] == "plan_spine"
    else:
        with pytest.raises(RuntimeError, match="light bake did not activate"):
            review.capture("godot", tmp_path, tmp_path, shot, rtx=True)
