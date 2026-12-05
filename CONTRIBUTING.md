# Contributing to Rainline

Rainline's supported broadcast surface is Godot 3D. The 2D OBS browser
renderer is a compatibility fallback, not a second feature target.

1. Branch from `main`. Keep each pull request focused and explain the user-facing change.
2. Start with the [README](README.md). Use the one-command launcher for live
   3D changes and the Godot capture fixtures for repeatable visual reviews.
3. Run the relevant checks from the repository root:

   ```sh
   python -m pip install -r requirements.txt -r requirements-dev.txt
   python -m pytest -q
   godot --headless --path godot-broadcast -- --smoke
   python scripts/godot_feed_smoke.py
   ```

   For side-game transitions, also run `python scripts/godot_rainline_rehearsal.py`.
   The Godot scripts require port 8765 to be free before they start their test feeds.

The Python engine owns legal moves, cards, and game outcomes. Godot displays
spectator-safe state; models must never receive the spectator feed. Preserve
loopback defaults, reconnect handling, and hidden-card boundaries. Keep paid
services, real-world wagering, and automatic public streaming out of the project.

For visual changes, include a matched in-engine capture. For a playback or
performance claim, list the OS, Godot and OBS versions, capture method, and
what ran. Distinguish fixture choices from real Ollama decisions and a Godot
capture from an OBS recording.

Do not commit local settings, private logs, credentials, live OBS profiles,
model weights, or recordings. Include source and redistribution terms for any
new audio, image, font, mesh, or clip. See [asset provenance](docs/ASSET_PROVENANCE.md)
and [private reporting](SECURITY.md).
