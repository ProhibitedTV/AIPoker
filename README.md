# AI Poker / Rainline Room

**English** · [Español](README.es.md) · [Português (Brasil)](README.pt-BR.md) · [Français](README.fr.md) · [Deutsch](README.de.md)

<!-- Keep the linked README translations in sync when changing this guide. -->

[![Python tests](https://github.com/ProhibitedTV/AIPoker/actions/workflows/python-tests.yml/badge.svg?branch=main)](https://github.com/ProhibitedTV/AIPoker/actions)

Rainline is a 3D cyberpunk casino broadcast for OBS. Four androids play Texas Hold’em using local Ollama models. The Python engine deals cards, enforces the rules, and settles hands; Godot reads a local spectator feed and uses one rendered camera to cover the table, pocket cards, board, and showdown. The launcher does not start OBS or go live.

![Rainline’s Godot poker room with four androids around a holographic table](docs/rainline-review/after/wide.png)

## What works on `main`

- **Default show:** Four-seat Hold’em with a 1080p Godot viewer. The launcher caps the viewer at 30 FPS by default.
- **Optional breaks:** Blackjack, Baccarat, Orbit slots, Liar’s Dice, European Roulette, Craps, and Sic Bo. `--3d-side-tables` enables them. The models vote after Hold’em settles; a strict majority of eligible seats is required to move, and the selected player can still decline. Each side round returns to Hold’em. The 3D Baccarat table deals in Player/Banker order and deducts a 5% commission from winning Banker picks.
- **Venue:** The poker club and Mira-7’s bar connect to the Pit, Orbit Arcade, Ghost Lounge, and Grand Concourse. Atlas has an animated trip to Orbit; most transitions still use camera cuts. [Reserved rooms](docs/rainline-floor-plan.md) are built scenery, not playable tables.
- **Lighting:** `--rtx` enables the Forward+ profile with [baked architectural lighting](docs/rainline-light-bake.md), bloom and ambient occlusion. Compatibility is the default. Test Godot, OBS and Ollama together before relying on an unattended broadcast.

## Start the 3D broadcast

Install Python 3.10+, [Ollama](https://ollama.com/) and the Godot 4.7.2
version used for verification. Create a virtual environment, activate it and
install the runtime dependencies:

```sh
python -m venv .venv
# Activate .venv/Scripts/activate on Windows or source .venv/bin/activate on Unix.
python -m pip install -r requirements.txt
```

Start Ollama if it is not already running and pull a model if you do not
have one installed. For a small local test, `ollama pull qwen2.5:0.5b`.
Copy `config.example.json` to `config.json` to select per-seat models,
personas and game settings. From the active Python environment, run:

```sh
python scripts/start_rainline.py
```

For Forward+ lighting, start the same show with `python scripts/start_rainline.py --rtx`. Omit `--rtx` if you want the default Compatibility renderer.

If Godot isn't on PATH, add `--godot "/path/to/Godot"`. The launcher starts the
engine, checks that its own spectator feed is ready, and requests a 1920×1080 Godot client window.
On a 1920×1080 desktop the launcher uses borderless fullscreen so window
decorations do not shrink the capture. Use `--preview-720p` for a smaller local preview.
Closing Godot stops the engine it started; it never replaces an existing server.
To check an already-running feed (including the manual two-terminal setup), run
`python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765`.

The manual engine/viewer commands, in separate terminals, are:

```sh
python main.py --broadcast-3d
godot --resolution 1920x1080 --path godot-broadcast -- --live --capture-1080p
```

The first command starts four-seat Hold’em on a loopback-only feed at
`http://127.0.0.1:8765/state`, with the camera pacing enabled and the
old browser viewer off. This does not start OBS or a public stream.
In OBS, capture the Godot window as one 1920×1080 source. Start with a
local recording. The 3D capture does not yet replace the legacy browser
audio mixer or the optional voice pipeline.

[3D OBS rehearsal guide](docs/obs-3d.md)

[Godot preview, diagnostics, and capture commands](godot-broadcast/README.md)

For a supervised preview of local-model drink orders and the side games,
start the engine with:

```sh
python scripts/stream_rainline.py --casino-rehearsal
```

The rehearsal uses a fresh profile and never starts OBS or Twitch. Standard
3D stays on Hold’em. See the [recording checklist](docs/obs-3d.md#3-rehearse-optional-side-games)
before running the extra games unattended.

## Legacy 2D viewer

The flat OBS browser source is deprecated for new setups. Existing scenes
can still use `python main.py --headless --continuous-play` with
`http://127.0.0.1:8765/overlay`. The Qt control room (`python main.py`)
stays available as a local operator tool. The [legacy 2D guide](docs/LEGACY_2D.md)
documents the browser preset, Windows launcher, and browser-only audio.
The two launch modes use the same port; stop one before starting the other.

## Verify and contribute

```sh
python -m pip install -r requirements-dev.txt
python -m pytest -m "not slow"
godot --headless --path godot-broadcast -- --smoke
python scripts/godot_feed_smoke.py
```

Build new viewer features in `godot-broadcast/`. Keep game rules in
`game.py` and public feed changes in the shared Python code so there is
one game engine and the legacy viewer can continue to read the same state.

See [contributing](CONTRIBUTING.md), [private security reporting](SECURITY.md),
and [license and asset provenance](docs/ASSET_PROVENANCE.md).
