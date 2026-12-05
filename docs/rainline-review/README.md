# Rainline broadcast finish review

Baseline: `866fd7e` (main, including the concurrent lounge/casino/3D-primary work).
The pass started at `7680b27`, then merged the newer main and refreshed all evidence.
These are native Godot 4.6 Compatibility-renderer
frames on Windows / RTX 3060, not concept art. Every PNG is 1920×1080. The scene's
existing capture fixtures fix the game state, camera, active player and pose;
animated rain can differ slightly between launches. No image grading or retouching.
Fixture imagery is separate from the real-engine feed regression below.

## Matched captures

Open the PNG links for full size. The contact sheet uses 320×180 stream thumbnails.

| Angle | Before | After |
| --- | --- | --- |
| Wide | [1080p](before/wide.png) | [1080p](after/wide.png) |
| Atlas pocket | [1080p](before/pocket0.png) | [1080p](after/pocket0.png) |
| Atlas | [1080p](before/cast0.png) | [1080p](after/cast0.png) |
| Vega | [1080p](before/cast1.png) | [1080p](after/cast1.png) |
| Nova | [1080p](before/cast2.png) | [1080p](after/cast2.png) |
| Echo | [1080p](before/cast3.png) | [1080p](after/cast3.png) |
| Mira-7 bar | [1080p](before/bar.png) | [1080p](after/bar.png) |
| Rail service, delivered | [1080p](before/service1.png) | [1080p](after/service1.png) |

![Matched stream thumbnails](thumbnails.jpg)

Additional native checks: [wide with cast LEDs off](after/wide-leds-off.png),
[drone in the aisle during delivery](after/service-in-flight.png).

## Visual assessment

Reviewed the matched frames at full size and on the thumbnail sheet. Atlas's flat
crown and broad shoulder steps, Vega's swept crest and low caps, Nova's peaked
hood and high mantle, and Echo's round receivers/asymmetric pack give the wide
shot distinct outlines. The LED-off frame checks the geometry without cast light
accents. Fine machining and contact nicks are portrait details; they are not
expected to resolve at 320×180. Pocket A/spade and 8/diamond remain readable at
that size. Covered pockets in wide and portraits retain identical backs.

The felt is matte and has filtered fibres instead of a metallic response. Metal
grain, rubber joints, smoky opaque visor clearcoat, chair upholstery and small
non-emissive edge nicks distinguish surfaces. Opaque visors preserve depth and
avoid transparent sorting through the face. The table remains the largest central
lit surface; quieter croupier/service accents and shaped bar bottles reduce
background glare. Mira-7 stays under the left windows. The drone's underside,
bumper and cup follow the existing aisle route and stand positions.

## Validation

- [Godot smoke output](godot-smoke.txt): all 52 rank/suit pairs, sealed backs,
  paced cuts, stale-feed fallback, service route checks, real Jolt chip contacts,
  and four-seat arm probes, plus the upstream casino and lounge aisle checks.
  The new hood also checks closed edges and winding.
- [Real spectator-feed regression](feed-regression.txt): actual `PokerGame` and
  `OverlayServer`, deterministic local decisions, real raise and five-chip splash,
  community cards, showdown, server outage and restart. Audits require one rendered
  camera and concealed ranks during wager/outage shots. No model service or paid API.
- [Capture output](captures.txt): final native 1920×1080 capture results.

Reproduce with the commands in `godot-broadcast/README.md`. `--cast-leds-off`
only changes cast identification material; `--service-in-flight` only selects
an instant inside the capture fixture. Neither changes live gameplay timing.

## Cost and performance limits

The pass adds silhouette meshes/draw submissions, increases sphere tessellation
from 14×7 to 24×12, and shares six small mipmapped procedural textures across the
cast and props. The felt adds derivative-filtered procedural work. This trades
some geometry, texture bandwidth and startup work for shape and surface quality.
It adds no rendered camera, shadow light, network asset or extra viewport.

### Matched local OBS recording measurements

Windows 10, RTX 3060, NVIDIA 621.47; Godot 4.6 Compatibility/OpenGL; OBS 33.0.3.
An isolated portable OBS profile captured only the Rainline window through WGC
(Windows Graphics Capture), client area, cursor off. Base and output 1920×1080,
30 fps, NV12 Rec.709 partial; NVENC H.264, CQP 23, P5/HQ, quarter-resolution
multipass, high profile, two B frames, lookahead 8, AQ on, local MKV. No microphone
or desktop-audio sources; the muxer contains a silent AAC track. Existing OBS
profiles were not changed. The recordings are local ignored artifacts, not uploads.

Each final comparison used approximately 15 seconds warm-up then 60 seconds
sampled every five seconds. Both ran the animated preflop fixture in the wide
shot, rather than a screenshot loop. To hold that shot, temporary copies of
each project used the same one-line benchmark override in `_select`:
`var selected: String = "wide"` in place of `director.choose(state, now, fresh)`.
The committed production director and its timing were not changed. Native
Godot `--print-fps` output was logged in both runs in addition to OBS statistics.
FFprobe confirmed actual H.264 1920×1080 at 30/1 in both files. Decoded frames at
2 and 68 seconds were inspected to verify actual game content, not a black source.

| OBS metric, steady sample interval | Before | After |
| --- | ---: | ---: |
| Median sampled composition time | 1.070 ms | 0.826 ms |
| Sampled composition-time range | 0.995–4.539 ms | 0.692–259.533 ms |
| Sampled active FPS range | 30.00–30.00 | 3.46–30.00 |
| Frames missed by rendering (counter delta) | 113 / 1801 (6.27%) | 115 / 1801 (6.39%) |
| Frames skipped by encoding (counter delta) | 126 / 1801 (7.00%) | 140 / 1801 (7.77%) |
| Godot median FPS, last 60 one-second reports | 60 | 60 |
| Godot FPS range, last 60 reports | 5–60 | 3–60 |

These frame losses fail a smooth-recording acceptance bar in **both** versions.
Five-second samples can miss stalls, as the baseline counters demonstrate.
The workstation was not isolated from other activity: the initial GPU check was
100% busy, while later spot checks during these experiments were lower. The cause
of the stalls was not established. Differences in these short runs are not evidence
of an FPS improvement or a graphics-cost reduction. The times above measure OBS
composition, not Godot GPU frame time. Native Godot logs show a median 60 FPS
in both versions at the display/vsync ceiling, with stalls down to 5 and 3 FPS;
see [before](before-godot-fps.txt) and [after](after-godot-fps.txt). Uncapped FPS
and GPU-only timing were not instrumented. No Windows Game Capture comparison, 30-minute soak, live-model
run, audio acceptance or live stream was performed.

Raw samples: [before](before-performance.json), [after](after-performance.json),
[summary and media verification](performance-summary.json). Earlier pilot pocket
recordings against the older main also stalled; the table uses the refreshed
wide comparison against `866fd7e`. Two setup attempts (missing portable modules
and a bad recording directory) were corrected before the completed recordings.
No FPS claim is inferred from screenshots.
