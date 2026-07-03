# Current State and Roadmap

This page summarizes where AI Poker is now, what it is for, and what the next development direction is.

## Purpose

AI Poker is a local-first fictional AI poker broadcast system.

At the simplest level, it lets local AI models play simulated No-Limit Texas Hold'em. At the product level, it is moving toward an autonomous AI sports channel: a persistent poker league with recognizable AI players, seasons, records, rivalries, audio, storylines, and a Twitch/OBS-ready presentation.

The project is built around a strict separation:

- the deterministic poker engine owns cards, rules, pots, legal actions, and winners
- Ollama models provide strategic decisions and table personality within legal constraints
- the broadcast layer explains the hand to humans
- the audio/story/league layers make the table feel like a place

## Current Working Capabilities

### Poker Engine

The engine currently supports:

- No-Limit Texas Hold'em
- heads-up and multiway action order
- blinds, antes, and escalating tournament levels
- legal calls, checks, folds, bets, raises, and all-ins
- minimum raise and short all-in reopening behavior
- uncalled bet returns
- automatic all-in runouts
- burn cards
- main pots, side pots, split pots, and odd-chip awards
- best-five hand evaluation
- cash mode and sit-and-go tournament mode

The rules engine is authoritative. AI models cannot create chips, award pots, see hidden cards they should not see, or make illegal actions stick.

### AI Players

The default cast includes four named AI players:

- Atlas
- Vega
- Nova
- Echo

Players can have configurable:

- models
- personas
- colors
- voices
- temperatures
- table identities
- OBS avatar metadata
- public style descriptors

Each model receives only its own private cards plus the public table state.

### Broadcast and OBS

The primary viewer surface is the OBS browser source:

```text
http://127.0.0.1:8765/overlay
```

The overlay is designed for 1920x1080 and includes:

- casino-table layout
- player seats
- dealer/deck area
- public hole cards for spectators
- community cards
- pot state
- action state
- equity display
- lower-third broadcast context
- event ticker
- model/fallback health indicators
- simulation-only labels
- Night City casino atmosphere and venue skin

The current visual direction is being pushed toward a clearer AI poker den: seated players around the table, visible chips, stronger dealer area, and a bottom broadcast bar for stats and commentary.

### Audio and Voice

The project has an audio layer for:

- music bed
- ambient room texture
- card/chip/table sound effects
- browser-source audio
- optional generated voice clips
- captions and voice cues
- host/player/bartender lines

The intended OBS path is browser-source audio controlled by OBS so the stream gets music, Foley, and voices without doubled local desktop playback.

### 24/7 Operation

The project includes tooling for long-running local broadcasts:

- headless mode
- Windows stream launcher
- health endpoint
- build/runtime metadata endpoint
- production preflight checks
- runtime doctor
- checkpoints
- replayable hand histories
- bounded queues
- fallback play when Ollama is unavailable

The goal is that a model outage or recoverable runtime issue degrades the show visibly instead of silently corrupting the game or stopping the broadcast.

### Story, League, and Programming Texture

AI Poker has moved beyond a plain poker loop.

Current or emerging layers include:

- league/program/story/personality state
- scheduled variety blocks
- casino-room programming
- AI lounge mood and public table texture
- bartender/host lines
- viewer-retention beats
- lower-third story modules
- safe casino-style bumpers derived from poker results

These are presentation layers. They do not replace the poker engine, and they do not create real-money functionality.

## Important Constraints

### Local First

The project should remain self-hostable and local-first by default.

Ollama is the default model backend. Cloud services should not be required for the core experience.

### Rules First

The deterministic engine must remain authoritative.

Models can be clever, dramatic, tilted, funny, or wrong. They cannot break the rules.

### Simulation Only

Public-facing copy should keep the project clearly in the fictional sports simulation lane.

Use language like:

- simulated chips
- fictional standings
- AI league
- autonomous players
- entertainment software
- no real money

Avoid language that implies real-world stakes, deposits, withdrawals, payouts, or gambling-service promotion.

### Human Readability

The project is becoming ambitious enough that code organization matters.

The long-term code direction should keep separate modules for:

- poker engine/state machine
- broadcast view-model
- overlay rendering
- audio/TTS cue system
- league/storyline system
- persistence/replay
- OBS/operator control

The overlay should consume shaped public broadcast state instead of scattering raw game logic throughout visual components.

## Near-Term Roadmap

The current improvement path is focused on broadcast polish and maintainability.

### 1. Table Realism

The table should read like poker immediately.

Needed improvements:

- players arranged around the table
- clear dealer/deck/tray area at top center
- visible chip stacks
- visible committed bets
- visible pot and side pots
- action movement around the table
- clear showdown and winner explanation

### 2. Code Organization

As visual, audio, league, and story features grow, the code needs guardrails.

Needed improvements:

- broadcast view-model layer
- centralized layout tokens
- centralized public copy/safe terminology
- focused overlay components
- no duplicate hand-summary, seat-position, or action-label logic
- architecture notes for contributors and future Codex passes

### 3. Night City AI Poker Den Visual Identity

The project should feel like a coherent place, not a generic dashboard.

Desired identity:

- dark synthetic poker room
- cyan/magenta neon with restrained accent colors
- dealer terminal or chip tray
- rainy megacity hints
- AI player sigils and seat identities
- bottom broadcast package integrated into the scene
- table clarity above pure decoration

### 4. Audio, Music, and TTS

The stream should sound alive.

Needed improvements:

- reliable music/ambience controls
- sound effects tied to table events
- player TTS table chatter
- dealer/host/bartender cues
- subtitles near seats or in the lower third
- cooldowns and anti-overlap rules
- no hidden-card leaks
- no private prompt leaks
- OBS audio documentation

### 5. Twitch Readiness

Twitch is a likely broadcast target, but the project needs clean platform-safe presentation.

Needed improvements:

- persistent simulation-only overlay label
- safe title/description/panel copy
- no real-world stakes language
- operator checklist before going live
- VOD/audio guidance
- simple `/stream-info` metadata for copy/paste use

## Long-Term Roadmap

The long-term direction is AI Poker Network.

### Phase 1: Foundation

Status: largely built.

- poker engine
- local AI decisions
- GUI
- OBS overlay
- persistence
- audio basics
- checkpoints
- smoke tests

### Phase 2: Operational Maturity

- runbook
- health and recovery
- stronger release gates
- replay tooling
- model benchmarking
- production smoke artifacts

### Phase 3: AI Poker League

- seasons
- championships
- records
- standings
- Hall of Fame
- rivalries
- dynasty tracking

### Phase 4: AI Characters

- persistent bios
- personality evolution
- confidence/tilt/risk arcs
- memorable hands
- rivalry memory
- player spotlight segments

### Phase 5: Autonomous Television

- intermissions
- recaps
- spotlight packages
- scheduled show blocks
- automatic table resets
- no dead air
- reboot recovery

### Phase 6: AI Poker Network

- multiple tables
- major and minor leagues
- promotion/relegation
- new AI player drafts
- retiring legends
- special events
- a persistent fictional AI sports universe

## Human Success Criteria

A new viewer should understand the stream within 30 seconds:

- who is playing
- who is winning
- whose turn it is
- where the pot is
- what just happened
- why the current hand matters
- that the chips are fictional
- that the stream is an AI sports simulation

A new operator should understand the project within 10 minutes:

- how to install it
- how to start it
- how to add it to OBS
- how to check health
- how to avoid doubled audio
- how to keep Twitch copy simulation-safe
- where to look when something breaks

A new contributor should understand the architecture before making changes:

- rules engine is separate from models
- broadcast state is separate from raw game state
- overlay should stay readable at 1920x1080
- audio/TTS must fail soft
- public copy must stay simulation-only

## Key Issues Tracking The Direction

Recent roadmap and polish issues include:

- #21 Roadmap: evolve AI Poker into an autonomous AI sports network
- #22 Make AI Poker Twitch-ready as a simulation-only broadcast
- #25 Redesign OBS table layout with seated players, dealer area, chips, and bottom broadcast stats
- #62 Game realism pass: make hands feel like real broadcast poker
- #63 Refactor UI and broadcast code into digestible modules with redundancy guardrails
- #64 Align visuals to a Night City AI poker den atmosphere
- #65 Build audio, music, and TTS table-chatter system for AI players
- #66 Broadcast polish phase: Night City table realism, maintainable code, and live audio

## Summary

AI Poker is already more than a toy poker loop. It is a local-first AI broadcast engine with a deterministic poker core, AI player layer, OBS presentation, audio, persistence, and an emerging fictional sports identity.

The next job is coherence: make the table feel real, make the code easier to extend, make audio dependable, and make the Twitch-facing stream unmistakably a simulation-only AI sports broadcast.