# Rehearse the 3D poker show in OBS

This is a **local recording test**, not a stream. The game is fictional and
uses no money. Do not add streaming credentials or start a stream for this
check. Keep the spectator endpoint on loopback, and never give it to an
AI player or banter model.

## Set up the scene

1. Start both the four-seat engine and Godot with
   `python scripts/start_rainline.py` from the repository root. Use
   `--model-lounge-orders --3d-side-tables` to rehearse the full casino.
   Confirm the title says **Rainline Room** and does not stay on **Feed Paused**.
   The launcher checks only the local spectator feed, never OBS or audio.
   If the game engine stops while the launcher is running, the launcher reports
   the exit and closes the viewer rather than silently restarting the show. If
   you close the viewer normally, it stops the game engine and exits cleanly.
   For the restart test, use the [two-terminal commands](../README.md#start-the-3d-broadcast)
   to leave Godot running when you stop and restart the engine.
2. In OBS, create a fresh scene collection. Check the Godot startup line reports a 1920×1080 client
   and confirm the captured source itself is 1920×1080 before fitting it to the
   canvas. A 1080p canvas does not prove the window was captured at 1080p. On Windows start with **Game Capture →
   Capture specific window** and target Rainline Room. For Forward+, check
   the OBS log for `vulkan shared texture capture successful` and verify
   the picture moves during a deal. If that is blank, try
   **Window Capture** for that window. Do not select an entire desktop that
   could expose unrelated windows. See [OBS Game Capture](https://obsproject.com/kb/game-capture-source).
3. If OBS opens the Auto-Configuration Wizard, close it before starting the
   recording test. Start at 1920×1080, 30 fps, and record to a local MKV. Use one application
   capture source: the Godot director handles all camera cuts. The 3D view is
   not an OBS Browser Source. Turn off microphones and desktop audio unless
   audio is the feature under review.

## Compare capture methods

On the RTX 3060 rehearsal machine, use Forward+ at 1080p30 and Game Capture
as the starting point. The local recording comparison used OBS 33.0.3,
NVENC H.264 CQP 23, preset P5 and Above Normal OBS process priority.
These are local recording settings. CQP does not set a network bitrate.

Keep the encoder fixed when comparing capture methods. Record the same
first handoff through the return walk, stop recording, and check the MKV
with its OBS log. In a short comparison, Window Capture missed 46 renders
and skipped 46 encoded frames. Game Capture reported zero of each.
Window Capture with x264 veryfast still missed 47 renders despite zero
encoding skips. Repeat on the intended machine before relying on the result.

## Isolate the first camera handoff

Before opening OBS, compare the same scripted first Slots visit on the native
Vulkan/Forward+ profile and on OpenGL Compatibility. Run these one at a time
with the casino feed stopped; these commands do not record or broadcast:

```powershell
python scripts/godot_rainline_rehearsal.py --visible --first-handoff-only --godot "path\to\Godot_console.exe"
python scripts/godot_rainline_rehearsal.py --visible --first-handoff-only --renderer compatibility --godot "path\to\Godot_console.exe"
```

The comparison changes both the renderer and the RTX-only effects flag.
A pass here checks the first camera handoff and return only, not the full
tour, OBS, or live models. The script prints the telemetry filename and, if
a cue times out, the latest observed feed events for that wait.

For a short comparison, use each printed log path in turn. This example
requires a minute of measured play and flags any interval over half a second.

```powershell
python scripts/summarize_rainline_telemetry.py artifacts/rainline-tour-EXAMPLE.jsonl --warmup-seconds 5 --min-seconds 60 --max-frame-ms 500
```

The analyzer validates every sample and excludes whole startup samples until
the requested warmup has elapsed. Check `excluded_seconds` for the actual
cutoff. Exit code 1 means the remaining run was too short or a frame exceeded
the selected limit. Each entry in `over_limit_samples` lists the full sample
window relative to viewer telemetry start and all shots in that window.
The exact frame and its camera cannot be recovered from aggregate samples.
The recording has its own time origin. Review startup and the saved video
separately, even when the viewer passes.

## Check the saved video

After stopping the local recording, run this from the repository root with
FFmpeg and ffprobe on your PATH. If an older bundled copy takes priority,
prepend the directory containing a current FFmpeg build just for this shell.
Use the actual MKV path.

```sh
python scripts/check_rainline_recording.py "artifacts/first hand.mkv"
```

For a local OBS Studio recording, include the matching session log before
moving or renaming the file. Use the original MKV and the OBS text log for
that run, which may contain multiple recordings.

```sh
python scripts/check_rainline_recording.py "artifacts/first hand.mkv" --obs-log "artifacts/obs-session.txt"
```

This option reads the English OBS Studio FFmpeg muxer summary for one
completed, unsplit recording at the exact path. It flags any render misses
or encoding skips, even when the decoded video contains 30 frames per second.
Keep these counts separate because one stall can affect both. A missing,
ambiguous or incomplete match exits with code 2. Without a log, the JSON
`obs` field is null. Keep raw logs local because they can include private
paths and other source names.

The check decodes the video and reports timestamps for black sections lasting
at least half a second and nearly static sections lasting at least two seconds.
Review those points in the player, including any long intentional holds. The
defaults expect 1920×1080, 30 FPS and at least 60 seconds. Use `--fps 60` for
a 60 FPS recording or `--min-seconds 1800` for a half-hour run.

Exit code 1 flags footage for review. Exit code 2 means the scan could not
complete. A clean scan still needs the camera, audio and OBS counter checks
below. A video with duplicated frames can report 30 FPS during a stall.

## Acceptance checks

- Check the action graphic: the thinking seat, executed fold/check, and chip
  movement should match the real action, not a scripted timer.
- Watch a four-seat hand from preflop to showdown in the recording, not just
  the preview. Verify wide and board shots hide pocket ranks, the pocket
  camera shows the acting seat, and folded seats do not appear at showdown.
- Restart just the spectator server. The same Godot window should go wide,
  show **Feed Paused**, and hide the cards before resuming without a new source.
- For a first supervised check, run one showdown. Compare the increase in
  OBS's rendering misses and encoding skips from start to end. If you see
  drops, compare Game Capture and Window Capture with the same scene,
  viewport, encoder and frame rate, and note other GPU workloads before
  changing graphics quality.
- For an unattended run, use a 30-minute local recording, review the first
  and last minute plus the outage, and record the actual frame rate, dropped
  frames, capture method, OBS/Godot versions and hardware. A successful short
  capture does not establish a stable or stream-ready broadcast.

The standalone 1080p Linux Godot captures and the synthetic game feed can be
checked without OBS. Screen and Window Capture are separate validation steps:
a detected window and a responsive OBS control API do not prove that OBS
recorded video.

## Interpreting a recording test

The Linux rehearsal can bring the Godot window into OBS through a loopback
video bridge and use OBS **Custom Output (FFmpeg)** to record to a local MKV.
That validates native OBS ingest, composition and file recording, not
Windows Game Capture. If an unpacked Linux build says it cannot start its
recording helper, use an installed OBS build for the normal muxer; do not
change permissions or antivirus settings just to get past the warning.
The desktop rehearsal should still use the dedicated Godot window and
include at least 30 minutes, a feed restart and a dropped-frame check.
A successful video-only test does not validate local model or voice audio.

### Optional model-directed rail orders

Add `--model-lounge-orders` to the four-seat headless command to replace
scripted 3D service cues with accepted orders from local Ollama. Once a hand
settles, one seat is offered a fictional drink or a pass. Only the model can
trigger a delivery, the feed marks unavailable/invalid replies as fallback
passes, and Godot does not replay old orders on reconnect. Keep the AI lounge
enabled. This first slice does not change seating or poker strategy rules; its
authored drink effects are unchanged. The model endpoint for this opt-in is
loopback only (`127.0.0.1:11434`).

## Opt-in native timing evidence

Create a fresh local output directory and start the private viewer with, for example:

```sh
python scripts/start_rainline.py --rtx --fps 30 --3d-side-tables --model-lounge-orders --recording-telemetry artifacts/rainline-30.jsonl
```

The directory must already exist and the log must not exist. For a full run, record locally in OBS for 31 minutes so the log contains at least 30 minutes of complete samples. The viewer flushes aggregated monotonic process-frame intervals approximately once per second, including camera coverage, frames slower than 1.5 times the target interval, and stale-feed time. There are no cards, model prompts, or player messages in the log. The last partial interval is intentionally omitted. This is not a GPU timer or a count of OBS frames. Review it with:

```sh
python scripts/summarize_rainline_telemetry.py artifacts/rainline-30.jsonl
```

The analyzer rejects malformed logs and exits nonzero if the measured duration is insufficient. Separately retain OBS rendering/encoding loss counters, actual recording resolution and duration, GPU memory/utilization (including Ollama), and feed restart observations. Do not infer a production pass from timing alone. Repeat with a new log at 60 FPS only after the 30 FPS baseline is stable.

If you close and relaunch Godot for a recovery check, choose a new log filename. The analyzer checks a single viewer process, so a short restart clip is separate from the continuous 30-minute timing baseline.

For an audio rehearsal, add `--native-audio` to the same launch command and use a fresh telemetry path. Check the actual OBS file for ambience and game cues, watch for clipping or doubled desktop/application audio, and review whether the mix is audible on both the wide shot and side-game cuts. This option plays a reviewed local bank if present; it never generates fallback sounds. Voices are not yet implemented.

### One-command supervised stream profile

After closing the previous engine, run `git pull --ff-only origin main`, install runtime dependencies and invoke `python scripts/stream_rainline.py --godot "C:/path/to/godot.exe"`. Defaults to the single installed qwen2.5:7b model for all four personas, 1080p30 Forward+, native audio, side games and model lounge orders. It warms the local model, waits for a real Ollama decision before opening the viewer, and saves unique local configuration and telemetry paths without overwriting config.json or the checkpoint. It never starts OBS. Run strict preflight again during the recording; the startup gate cannot prove uninterrupted future model availability.

### Visible complete-flow rehearsal (not autonomous play)

Stop the normal show first. `python scripts/godot_rainline_rehearsal.py --visible` launches a 1080p30 Forward+ test window with actual native audio, first-hand complete Hold'em streets, drink service, all seven side games in a deterministic order, four walks and returns, and final poker resumption. The fixture decisions are deliberately scripted; this is not a real Ollama broadcast. It has no history/checkpoint path, does not write the production checkpoint, refuses a competing feed, and saves a unique telemetry file in artifacts. Windows portable Godot472 is discovered or use `--godot` explicitly. Normal streaming is `python scripts/stream_rainline.py`.

### Offline WSL audio production

Stop the casino, Ollama models and other GPU/Factory jobs before generation. From the repository in WSL as the existing Anubis user:

```bash
bash scripts/run_rainline_audio.sh plan
bash scripts/run_rainline_audio.sh sfx --idle-confirmed
bash scripts/run_rainline_audio.sh music --idle-confirmed
```

No installs or downloads. Stable Audio reuses the cached local model revision (override RAINLINE_SFX_REVISION with the existing pin); ACE-Step reuses the NightGrid music factory (set NIGHTGRID_ROOT if not discovered). Both run serially under the existing per-user audio lock and check GPU usage/temperature. The operator must stop other Factory jobs; the lock does not cover every visual render. Raw and mastered WAVs plus provenance and technical metrics are saved in artifacts/audio-candidates/take-1. Listen to every mastered WAV, check exact model/output rights for public streaming, and approve explicitly:

```bash
python3 scripts/rainline_audio.py approve --listened --rights-checked
```

Only reviewed hash-matched assets play. To regenerate a rejected take, use --take 2 and --candidates artifacts/audio-candidates/take-2 (for both generation and approval). Approval refuses existing bank directories; choose a new --bank and set RAINLINE_AUDIO_DIR to its absolute Windows path before launch. Set RAINLINE_AUDIO_DIR to the production bank when using the isolated rehearsal checkout. Missing cues stay silent. No voices are included in this pass.
