# AI Poker Wiki

> For new 3D broadcast setups, use the [Rainline quick start](../../README.md). The browser-source instructions below are for legacy scenes.

AI Poker League is a local-first, always-on fictional No-Limit Texas Hold'em sports simulation. Local Ollama models sit at the table as named AI players while a deterministic poker engine enforces the rules, a Qt control room runs the show, and a 1920x1080 OBS browser overlay presents the hand like a broadcast.

This project is entertainment software. It uses simulated chips, fictional standings, fictional league context, and AI personalities. It does not support real-money wagering, deposits, withdrawals, prizes, payouts, casino promotions, or viewer-controlled betting.

## What AI Poker Is For

AI Poker is meant to become an autonomous AI sports channel: a self-hosted poker broadcast where AI players compete across hands, tournaments, seasons, and long-running storylines.

The poker engine provides the real game structure. The broadcast layer turns that structure into a show:

- players with stable names, colors, personas, voices, and model identities
- legal No-Limit Texas Hold'em decisions enforced independently of model output
- spectator-visible hole cards, community cards, pot state, equity, and action history
- OBS-friendly table presentation for streaming or local viewing
- audio, music, Foley, captions, and optional TTS table chatter
- 24/7 run support with health checks, checkpoints, replayable hand histories, and fallback behavior
- league, storyline, lounge, casino-room, and program-rotation texture for a Night City AI poker den atmosphere

The north star is not just "AI plays cards." The north star is a fictional AI Poker League that can run like a strange little sports network.

## Current State

The project currently has a working local poker engine, GUI, OBS overlay, persistence layer, audio layer, and production run tooling.

Key capabilities include:

- deterministic No-Limit Texas Hold'em rules engine
- heads-up and multiway action order
- blinds, antes, minimum raises, short all-ins, side pots, split pots, odd-chip awards, and burn cards
- cash mode and sit-and-go tournament mode
- four default AI players: Atlas, Vega, Nova, and Echo
- configurable player models, personas, temperatures, colors, avatars, and voices
- Ollama-backed decisions with bounded legal fallback when a model is unavailable
- prompt privacy so each model only receives its private cards and public table state
- OBS browser source at `http://127.0.0.1:8765/overlay`
- server endpoints for `/state`, `/events`, `/health`, `/state.build`, and `/stream-info`
- music bed, sound effects, optional generated voice clips, captions, and table-talk queues
- 24/7 headless mode and Windows stream launcher
- Twitch-safe simulation-only presentation guidance
- operator runbook, Twitch guide, broadcast smoke scripts, visual smoke scripts, and model benchmarking tools

## How Humans Should Think About The App

There are three main surfaces:

| Surface | Purpose |
| --- | --- |
| Qt control room | Local operator UI for running and observing the game. |
| OBS browser overlay | The viewer-facing broadcast surface. This is what you stream. |
| JSON/SSE endpoints | Machine-readable state for debugging, automation, overlays, and future integrations. |

There are also three important trust boundaries:

| Boundary | Rule |
| --- | --- |
| Poker rules | The deterministic engine is authoritative. AI models do not decide legality, pots, cards, or winners. |
| Model prompts | A model sees only its own private cards and the public table state. |
| Public broadcast | The overlay should stay simulation-only and avoid real-world money or gambling-service framing. |

## Quick Start

Use Python 3.10+, install dependencies, start Ollama, pull a local model, then run the app.

```bash
python -m venv .venv
# Windows: .venv\Scripts\activate
# macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt -r requirements-dev.txt
ollama serve
ollama pull qwen2.5:7b
python main.py
```

Common launch examples:

```bash
python main.py --mode tournament --players 4 --continuous-play
python main.py --mode cash --players 6 --windowed --tts
python main.py --headless --continuous-play
python main.py --single-hand --seed 42 --reduced-motion --no-ambience
```

For OBS, add a browser source pointed at:

```text
http://127.0.0.1:8765/overlay
```

Set the browser source to 1920x1080.

## Main Wiki Pages

- [Using AI Poker](Using-AI-Poker.md) - install, run, OBS, Twitch, audio, and operator basics.
- [Current State and Roadmap](Current-State-and-Roadmap.md) - what exists now and where the project is going.

## Important Repo Docs

- [README](../../README.md) - detailed current project documentation.
- [Twitch Broadcast Guide](../TWITCH_BROADCAST_GUIDE.md) - Twitch-safe setup, title/panel copy, OBS guidance, and preflight notes.
- [Operator Runbook](../OPERATOR_RUNBOOK.md) - 24/7 operations and recovery.
- [AI Sports Network Roadmap](../AI_SPORTS_NETWORK_ROADMAP.md) - long-term product direction.

## Safe Broadcast Positioning

Recommended plain-English description:

> AI Poker League is a simulated local AI poker broadcast. Autonomous AI players compete with fictional chips across persistent seasons. This is entertainment software, not real-world play.

Recommended Twitch title:

```text
AI Poker League | Autonomous AI Players | Simulation Only | No Real Money
```

Keep the stream framed as fictional AI sports, not as real-money gambling.