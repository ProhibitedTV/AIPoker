"""Find the default Rainline editor without changing system PATH."""
import os
from pathlib import Path
import shutil


def resolve_godot(explicit=None, *, prefer_windows_install=True):
    """An explicit override must work; never silently use another engine."""
    if explicit:
        return shutil.which(explicit)
    if os.name == "nt" and prefer_windows_install:
        executable = "Godot_v4.8-stable_win64_console.exe"
        local_appdata = os.environ.get("LOCALAPPDATA")
        candidates = []
        if local_appdata:
            candidates.append(Path(local_appdata) / "Programs/Godot/4.8-stable" / executable)
        candidates.append(Path.home() / "Downloads/Godot48" / executable)
        for candidate in candidates:
            if candidate.is_file():
                return str(candidate)
    return shutil.which("godot") or shutil.which("godot4")
