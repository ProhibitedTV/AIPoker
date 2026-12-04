# Rehearse the 3D poker show in OBS

This is a **local recording test**, not a stream. The game is fictional and
uses no money. Do not add streaming credentials or start a stream for this
check. Keep the spectator endpoint on loopback, and never give it to an
AI player or banter model.

## Set up the scene

1. Start the poker engine with its local spectator overlay server enabled.
   Run `godot --path godot-broadcast -- --live` from the repository root.
   Confirm the title says **Rainline Room** and does not stay on **Feed Paused**.
2. In OBS, create a fresh scene collection. On Windows try **Game Capture →
   Capture specific window** and target Rainline Room. If that is blank, try
   **Window Capture** for that window. Do not select an entire desktop that
   could expose unrelated windows. See [OBS Game Capture](https://obsproject.com/kb/game-capture-source).
3. Start at 1920×1080, 30 fps, and record to a local MKV. Use one application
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
