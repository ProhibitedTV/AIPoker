# Rainline 3D: local OBS rehearsal

**English** · [Español](obs-3d.es.md) · [Português (Brasil)](obs-3d.pt-BR.md) · [Français](obs-3d.fr.md) · [Deutsch](obs-3d.de.md)

## 1. Start Rainline

Use the [main setup guide](../README.md) to install Python, Ollama and Godot. From the repository root with the Python environment active and Ollama running, start Hold’em:

```sh
python scripts/start_rainline.py
```

Use `--godot "/path/to/Godot"` if Godot is not on PATH. Closing the Godot window stops only the engine process the launcher started. `--preview-720p` is for a smaller preview rather than validating 1080p.

For the Forward+ Vulkan profile with baked architectural lighting, bloom and ambient occlusion, use:

```sh
python scripts/start_rainline.py --rtx
```

Both profiles default to a 30 FPS cap. Start there if the GPU also runs OBS and Ollama. Omit `--rtx` to compare against Compatibility; use `--rtx --no-baked-venue` to isolate the bake while keeping the other Forward+ effects. Change one setting at a time. Software-rendered tests do not measure performance on your GPU.

## 2. Capture one Godot window

1. Set the OBS canvas and output to 1920×1080 and 30 FPS for a like-for-like test.
2. Add one Game Capture or Window Capture source, whichever works in your OBS setup, and select the Godot window. You don't need one source per camera. Check that the preview fills the canvas without clipping.
3. Select **Start Recording**, not **Start Streaming**. Let one full hand reach showdown. In playback, check that the table, pocket cards, action graphics and result are readable; check audio separately. The 3D build doesn't automatically inherit music or voices from the old browser overlay.
4. With OBS still recording, stop and restart the Rainline launcher. If OBS doesn't reacquire the new Godot window automatically, reselect it. Confirm the feed resumes and the next hand is visible. In OBS **Stats**, check frames missed due to rendering lag and skipped due to encoding lag; also note model response time.

## 3. Rehearse optional side games

Once Hold’em is stable, run a separate full-casino session with Ollama running:

```sh
python scripts/stream_rainline.py --casino-rehearsal
```

This launches the 1080p Forward+ viewer at 30 FPS with native sound and
local Ollama decisions. It enables model drink orders and the seven native side
games without loading your personal config, stakes, checkpoint, or saved results.
Free-text model commentary stays off; gameplay choices still come from Ollama.
The launcher never starts OBS or Twitch.

1. **Record locally.** In OBS, capture just the Godot window and its audio.
   Leave the stream off. Record at least 30 minutes on the machine that will
   actually run Godot, Ollama, and OBS together.
2. **Check coverage.** Watch a Hold’em showdown and a complete side game,
   including the move out and the return to Hold’em. For the dice and roulette
   update, check a Craps roll, a Sic Bo roll, and a roulette spin: each result
   must stay off-screen until the dice or ball settle. A strict majority of
   eligible seats must vote to move; the rehearsal does not force a switch.
   If a game never comes up, its live-model recording check is still pending.
3. **Review the recording and load.** Look for a black or frozen source, audio
   dropouts, and unreadable result text. Check OBS Stats for rendering and
   encoding lag, and watch GPU memory on the production machine. Run the
   timing summary against the new telemetry path printed at launch:

   ```sh
   python scripts/summarize_rainline_telemetry.py "<telemetry path>" --min-seconds 1800
   ```

The timing summary measures Godot, not OBS capture quality or Twitch playback.
A short or incomplete recording does not qualify the full casino for unattended use.

## 4. Rehearse the Hold’em broadcast profile

```sh
python scripts/stream_rainline.py --unattended
```

This launches a fresh 3D Hold’em session with real local Ollama decisions, native
sound effects, and authored Godot captions. It does not inherit a personal
profile or publish free-text model chatter. Side games and model drink orders
are off in this profile. The flag does not start OBS or arm the broadcast guard.

### Test the OBS guard before going live

1. In a dedicated OBS profile and scene collection, capture only Rainline.
   Disable global desktop audio and microphone inputs.
2. In **Tools → Scripts**, add `scripts/rainline_obs_guard.lua`. Set the exact
   profile, scene collection, and capture scene. Choose the **new** telemetry
   file printed by the launcher and leave **Recording guard** selected.
3. Arm the guard, wait for gameplay to advance, and start a local recording.
   Close the Godot viewer. Confirm that OBS stops and finalizes the recording.
   Also test the session time limit with the feed still healthy.
4. For a bounded public session, select streaming mode in the guard instead,
   choose a time limit, and independently verify capture and the destination.
   The guard will stop on stale viewer samples, sustained loss of live model
   decisions, stalled gameplay, an unexpected scene, or the session time limit.

The guard does not detect a black OBS source, verify delivery to Twitch, or
restart a session. Check those separately. Do not use the guard in a shared
profile used by other productions.

## Troubleshooting

- **Feed looks stuck:** Check that this session owns port `8765`. The launcher will not replace another server. Run the preflight against the running feed:

```sh
python scripts/production_preflight.py --broadcast-3d --url http://127.0.0.1:8765
```

- **Want to isolate OBS or Ollama?** With port `8765` free (close the launcher first), run these local engine/Godot checks. They use fixed choices rather than live inference, and do not test OBS capture or GPU throughput:

```sh
python scripts/godot_feed_smoke.py
python scripts/godot_rainline_rehearsal.py
```

[Full Godot reference](../godot-broadcast/README.md) · [Lighting profiles and bake](rainline-light-bake.md)
