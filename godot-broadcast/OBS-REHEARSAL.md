# Rehearse the 3D poker show in OBS

This is a **local recording test**, not a stream. The game is fictional and
uses no money. Do not add streaming credentials or start a stream for this
check. Keep the spectator endpoint on loopback, and never give it to an
AI player or banter model.

## Set up the scene

1. Start the poker engine with its local spectator overlay server enabled.
   Run `godot --path godot-broadcast -- --live` from the repository root.
   Confirm the title says **Rainline Room** and does not stay on **Feed Paused**.
   Use a four-seat configuration. The default engine action delay (1.25 s)
   is shorter than the 3D director's normal hold (2.4 s). Give the director
   time to show the cards by starting the engine at about 2.85 seconds per
   action, and keep side-room programs off in this scene:
   ```text
   python main.py --headless --continuous-play --players 4 --overlay-port 8765 --action-delay 2.85 --stage-delay 1.2 --hand-delay 3.5 --no-variety-rotation --no-casino-program --mute --no-voice-clips
   ```
   Review your existing config first: the spectator host must remain
   `127.0.0.1`. The OBS scene captures the Godot window, not that endpoint.
2. In OBS, create a fresh scene collection. On Windows try **Game Capture →
   Capture specific window** and target Rainline Room. If that is blank, try
   **Window Capture** for that window. Do not select an entire desktop that
   could expose unrelated windows. See [OBS Game Capture](https://obsproject.com/kb/game-capture-source).
3. If OBS opens the Auto-Configuration Wizard, close it before starting the
   recording test. Start at 1920×1080, 30 fps, and record to a local MKV. Use one application
   capture source: the Godot director handles all camera cuts. The 3D view is
   not an OBS Browser Source. Turn off microphones and desktop audio unless
   audio is the feature under review.

## Acceptance checks

- Watch a four-seat hand from preflop to showdown in the recording, not just
  the preview. Verify wide and board shots hide pocket ranks, the pocket
  camera shows the acting seat, and folded seats do not appear at showdown.
- Restart just the spectator server. The same Godot window should go wide,
  show **Feed Paused**, and hide the cards before resuming without a new source.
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
