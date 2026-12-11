from types import SimpleNamespace

from scripts import rainline_godot


def test_windows_install_precedes_portable_and_path(tmp_path, monkeypatch):
    appdata = tmp_path / "AppData" / "Local"
    executable = "Godot_v4.8-stable_win64_console.exe"
    installed = appdata / "Programs/Godot/4.8-stable" / executable
    portable = tmp_path / "Downloads/Godot48" / executable
    for candidate in (installed, portable):
        candidate.parent.mkdir(parents=True)
        candidate.touch()
    monkeypatch.setattr(rainline_godot, "os", SimpleNamespace(name="nt", environ={"LOCALAPPDATA": str(appdata)}))
    monkeypatch.setattr(rainline_godot.Path, "home", lambda: tmp_path)
    monkeypatch.setattr(rainline_godot.shutil, "which", lambda name: name if name == "godot" else None)
    assert rainline_godot.resolve_godot() == str(installed)
    assert rainline_godot.resolve_godot(prefer_windows_install=False) == "godot"
    rainline_godot.os.environ.clear()
    assert rainline_godot.resolve_godot() == str(portable)
    portable.unlink()
    assert rainline_godot.resolve_godot() == "godot"
    assert rainline_godot.resolve_godot("not-installed") is None
