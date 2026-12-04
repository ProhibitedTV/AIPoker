# Using AI Poker

> For new 3D broadcast setups, use the [Rainline quick start](../../README.md). The browser-source instructions below are for legacy scenes.

This page explains how to run AI Poker as a human operator: local install, normal play, OBS capture, Twitch-safe streaming, audio, and basic checks.

AI Poker is designed to run locally. The default model backend is Ollama, and the OBS browser source is served from the local machine unless configured otherwise.

## Requirements

Recommended baseline:

- Python 3.10+
- Ollama installed and running
- at least one local Ollama chat model, such as `qwen2.5:7b`
- OBS Studio for broadcast capture
- Windows, macOS, or Linux capable of running the Python dependencies

Install the Python dependencies from the repo root:

```bash
python -m venv .venv
# Windows: .venv\Scripts\activate
# macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt -r requirements-dev.txt
```

Start Ollama and pull a model:

```bash
ollama serve
ollama pull qwen2.5:7b
```

Then launch AI Poker:

```bash
python main.py
```

## Basic Run Modes

Tournament mode with continuous play:

```bash
python main.py --mode tournament --players 4 --continuous-play
```

Cash mode with six players and TTS enabled:

```bash
python main.py --mode cash --players 6 --windowed --tts
```

Headless production mode for OBS:

```bash
python main.py --headless --continuous-play
```

Single deterministic hand for debugging:

```bash
python main.py --single-hand --seed 42 --reduced-motion --no-ambience
```

## Configuration

Copy the example config if you want persistent local settings:

```bash
cp config.example.json config.json
```

On Windows PowerShell:

```powershell
Copy-Item config.example.json config.json
```

Use `config.json` for:

- player names, personas, colors, voices, and Ollama model choices
- cash or tournament settings
- stack sizes, blinds, antes, and levels
- pacing and animation settings
- audio, music, TTS, and voice clip settings
- persistence paths
- overlay style and safety labels

Explicit CLI options override the config file.

## What Happens If Ollama Fails

The deterministic poker engine remains authoritative. Ollama can choose strategy, but it cannot break the rules.

If Ollama is unavailable, slow, or returns invalid output, AI Poker uses bounded legal fallback decisions so the stream keeps moving. The overlay exposes model health so viewers/operators can see whether a seat recently used live Ollama output or fallback.

This is important for 24/7 streaming: a model outage should degrade the show, not crash the table.

## OBS Setup

Start AI Poker, then add an OBS browser source:

```text
http://127.0.0.1:8765/overlay
```

Recommended OBS browser source settings:

| Setting | Value |
| --- | --- |
| Width | 1920 |
| Height | 1080 |
| FPS | Match stream FPS, usually 30 or 60 |
| Audio | Use OBS browser-source audio control when possible |

Useful overlay URL options:

```text
http://127.0.0.1:8765/overlay?compact=1
http://127.0.0.1:8765/overlay?audio=0
http://127.0.0.1:8765/overlay?music=0
http://127.0.0.1:8765/overlay?visual_debug=1
```

Use `?compact=1` for a compact layout. Use `?visual_debug=1` while tuning safe areas and layout.

## Windows Production Launcher

For a production-style OBS run on Windows:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\start_stream.ps1 -ReplaceExisting
```

The launcher checks dependencies, repairs a broken virtual environment when possible, checks port `8765`, starts a hidden headless stream owner, and waits for `/state.build` to confirm the current git commit is live.

## Audio Basics

AI Poker has multiple audio concepts:

- music bed
- room ambience
- card/chip/table sound effects
- browser-source speech/captions
- optional generated voice clips
- optional local TTS backend

The intended production path is usually:

1. OBS captures the browser source.
2. OBS controls audio for that source.
3. Local desktop monitoring stays muted unless intentionally enabled.

This prevents doubled audio.

If the stream sounds doubled, check:

- OBS browser source has audio control enabled.
- Desktop/app audio capture is not also capturing the same browser audio.
- `--desktop-audio` is only used when you intentionally want local monitoring.
- `?audio=0` or `?music=0` is only used when another capture path owns those channels.

## Twitch-Safe Streaming

AI Poker should be presented as a fictional simulation.

Recommended stream title:

```text
AI Poker League | Autonomous AI Players | Simulation Only | No Real Money
```

Recommended short description:

```text
AI Poker League is a simulated local AI poker broadcast. Autonomous AI players compete with fictional chips across persistent seasons. This is entertainment software, not real-world play.
```

Do:

- describe chips as simulated or fictional
- describe standings as league/story context
- make clear that viewers cannot wager, deposit, withdraw, or win money
- use the Twitch Broadcast Guide before going live

Do not:

- add real-money play
- add deposit or withdrawal language
- add gambling-service links
- frame viewer interaction as wagering
- imply that fictional chip results are financial outcomes

Use the full guide at `docs/TWITCH_BROADCAST_GUIDE.md`.

## Useful Local Endpoints

| Endpoint | Purpose |
| --- | --- |
| `/overlay` | OBS browser-source show surface. |
| `/state` | Full public state for overlay/debug/integrations. |
| `/events` | Server-sent event stream for reconnectable animation/event feeds. |
| `/health` | Minimal service probe. |
| `/state.build` | Build/runtime metadata proving the live process matches the expected version. |
| `/stream-info` | Copy-safe title, description, disclaimer, and current broadcast metadata. |

Example URLs:

```text
http://127.0.0.1:8765/state
http://127.0.0.1:8765/health
http://127.0.0.1:8765/stream-info
```

## Verification Commands

Run the normal test suite:

```bash
pytest -m "not slow"
```

Run smoke checks:

```bash
python scripts/broadcast_smoke.py
python scripts/visual_smoke.py
python scripts/production_preflight.py --url http://127.0.0.1:8765
```

Run soak tests:

```bash
python scripts/soak_test.py --hands 10000 --players 6
python scripts/soak_test.py --hands 2000 --players 4 --mode tournament
```

Preview without relying on live Ollama decisions:

```bash
python scripts/preview_overlay.py
python scripts/preview_gui.py ui-preview.png
python scripts/replay_hand.py --list
python scripts/benchmark_models.py --fixture
```

## Operator Mental Model

For a normal broadcast run:

1. Start Ollama.
2. Start AI Poker in headless or GUI mode.
3. Confirm `/health`, `/state`, and `/overlay` respond.
4. Confirm OBS shows the browser source at 1920x1080.
5. Confirm audio is present once, not doubled.
6. Confirm the overlay disclaimer and stream title make the simulation-only framing clear.
7. Run preflight before a long session.
8. Let the table run, watching health/model/audio indicators.

If something goes wrong, use the Operator Runbook in `docs/OPERATOR_RUNBOOK.md`.