"""Shared media discovery for desktop audio, spectator feed and diagnostics."""

from pathlib import Path

MUSIC_EXTENSIONS = frozenset({".wav"})
DESKTOP_SOUND_EFFECT_EXTENSIONS = frozenset({".wav"})
BROWSER_SOUND_EFFECT_EXTENSIONS = frozenset({".mp3", ".ogg", ".wav"})


def iter_media_files(directory, extensions):
    """Discover regular files non-recursively in stable case-insensitive order."""
    root = Path(directory)
    if not root.is_dir():
        return ()
    allowed = {suffix.lower() for suffix in extensions}
    return tuple(sorted(
        (path for path in root.iterdir()
         if path.is_file() and path.suffix.lower() in allowed),
        key=lambda path: (path.name.lower(), path.name),
    ))


def discover_music_tracks(directory, extensions=MUSIC_EXTENSIONS):
    return iter_media_files(directory, extensions)


def discover_sound_effects(directory, extensions=BROWSER_SOUND_EFFECT_EXTENSIONS):
    """Return supported named cues, preserving last-sorted-file precedence."""
    effects = {}
    for path in iter_media_files(directory, extensions):
        normalized = path.stem.lower().replace("-", "_").replace(" ", "_")
        if "card" in normalized and "flip" in normalized:
            effects["card_flip"] = path
    return effects
