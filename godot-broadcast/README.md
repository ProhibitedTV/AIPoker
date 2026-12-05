# Rainline Room 3D

The primary Godot broadcast viewer for AI Poker. One connected casino, four original
seated androids, and a single rendered camera. No model calls, accounts, network assets or OBS
outputs are required to review the synthetic preview.

- `godot --path godot-broadcast`: play the deterministic fixture preview.
- `godot --headless --path godot-broadcast -- --smoke`: check wide, pocket,
  cooldown, showdown and stale-feed fallback.
- Start the live engine with `python main.py --broadcast-3d` from the repository root.
- `godot --path godot-broadcast -- --live`: read the local spectator
  feed at `127.0.0.1:8765/state`. Godot cannot change the game or send cards to models.
- With the Python project dependencies installed and port 8765 free, run
  `python scripts/godot_feed_smoke.py` from the repository root. This uses the real
  game engine and restarts the local overlay server with deterministic decisions.
  It requires no OBS or model service.
- `godot --resolution 1920x1080 --path godot-broadcast -- --capture=pocket0:/tmp/pocket.png`
  captures the same scene from a synthetic fixture without streaming. Other names
  are `wide`, `board`, `showdown`, and `pocket1` through `pocket3`.

The wide camera establishes each hand; pocket angles follow a valid acting seat,
board frames cover the community cards, and showdown returns to the table. The
automatic detail cuts have a minimum dwell to avoid reacting to every feed refresh.
If the acting seat changes during cooldown, cut to wide rather than linger on
old cards. A stale feed returns to wide and hides all card faces. The showdown
shot excludes folded and eliminated seats. Public
broadcasts must remain fictional, and local AI actors must not use the
spectator feed.

The room uses one shadow-casting key light. Covered hole cards render dark; folded, eliminated, and stale-feed
pockets disappear. These visual markers are not a substitute for the separate
spectator-feed boundary that keeps hole cards out of actor inputs.

The compact on-screen graphic keeps the hand, street, and chip pot visible
without covering the center of the table. Pocket shots show the room's fixed
seat alias, not a model or account name. The readout hides old hand and pot
details when the feed pauses and omits the zeroed pot after a showdown payout.

The club backdrop uses 3D window frames and fixtures, an original two-layer
skyline shader with continuous rain, and two short-range perimeter lights.
It loads no assets over the network, adds no shadow pass or extra camera, and
keeps the neutral table key and all spectator visibility rules unchanged.

Exposed cards use cyan spade/club and magenta heart/diamond projections. Every
suit has an original vector icon rather than relying on system emoji fonts.
The dark, translucent panels use one shared mesh and three materials, with an
opaque identical back for all unrevealed cards. The camera director still
controls which seats, ranks and suit icons a spectator can see.

The projection table uses an original navy composite surface, low-contrast
circuit grid, five board guides and an illuminated rail. A small bracket
marks the acting seat during active betting only; it clears on a feed outage,
board transition, or showdown. The effect needs no extra light, camera, or pass.

Atlas, Vega, Nova and Echo have distinct in-scene helmet profiles, armor
accents and seated proportions. A damped lean and head tilt follow the public
acting-seat marker, easing back to idle between turns or on feed loss.
`--capture=cast0:/tmp/atlas.png` through `cast3` render fixture-only character
portraits without changing the broadcast camera sequence.

The cast has four short scripted caption banks, separate gestures and small
signature accessories. The caption layer takes only an active seat, hand
number and street, waits for a stable turn, and keeps at least 7.2 seconds
between lines. It clears on a stale feed or street change. No cards, private
model input, inference or TTS are involved. Use `--quiet-cast` to hide live captions.

Five-digit hands flex at the knuckles and fingertips. A new positive-chip
call, bet, raise or all-in can trigger a short reach-and-slide animation for
one representative chip. The game still owns pot and stack amounts. The
viewer ignores forced blinds, checks, duplicate snapshots, and archived
actions at reconnect, and resets an in-progress gesture if the feed drops.
`--capture=grip0:/tmp/hand.png` through `grip3` show fixture-only hand details.

Larger bets and raises release three or five physical chips after the hand
slides its representative chip. All-ins use five; calls never splash.
The isolated Godot/Jolt simulation pools five rigid bodies and a fitted
tabletop collider. Gravity, friction, bounce and chip contacts move the
chips after release, without writing to the game or pot. Hands lift on
approach and retract after release; palm, finger, elbow and forearm probes
keep the arm above the rail and projection surface.

Normal camera cuts use a 2.4-second dwell when the shot remains valid.
A chip close-up runs for up to 2.8 seconds and returns to a 1.25-second
wide hold, unless an outage or new hand cancels it. Fast re-raises get a
hand gesture, not another immediate close-up. Pocket cards stay covered
through the chip close-up. No second rendered camera or pause to the game.
Settled chips remain visible after the cut back to wide. The next street,
showdown, new hand, or feed interruption clears the single decorative cluster.
Use `--splash-demo=0` through `3` for an unconnected close-up fixture.

### Dealer and card choreography

The far-rail croupier deals holographic pockets face-down in two passes. Board cards
slide out separately on the flop, turn, and river; a board deal keeps a pocket cam
from hiding the action. Wager shots and showdown still take priority. This is visual
only: the dealer does not generate cards, delay the game, or expose pocket ranks.
A stale spectator feed hides the cards and resets the motion. Reconnecting into an
existing board shows the current cards without replaying the deal.

Preview the animated fixture without a server or model:
`godot --path godot-broadcast -- --deal-demo`.

### Mira-7 and the synth bar

Mira-7 is the existing AI bartender, now modeled at the near end of the
Rainline bar. When the engine's lounge service round changes, she serves
after showdown without cutting away from the cards. The graphic uses the
engine's fictional load, risk, bluff, and focus modifiers. Godot doesn't change
those modifiers, use real alcohol, or affect the deck or payouts. The graphic
won't replay on reconnect or carry over to a new hand. Start the engine with
`--no-ai-lounge` to keep the bar as background only.

Capture a local close-up with `--capture=bar:/absolute/file.png`.

A rail-service drone runs from the bar in the left window bay, stays outside
the felt and drops the drink on the selected seat's side stand. The seat
doesn't leave the table. Capture details with `--capture=service1:/tmp/service.png`
(or `service0`, `service2`, `service3`, `servicewide`).

The close-up models have actual chamfered geometry: layered breastplates,
collar hardware, fasteners and distinct optical assemblies on the four
players, Mira-7 and the croupier. The small rail-service craft has a lit
segmented underside. These details ride the existing rigs and add no
camera or light; hand, chip, and service collision envelopes are unchanged.

### Lounge scene preview
Rainline has a two-seat lounge beside Mira-7’s bar. Preview the dedicated shot
with `--capture=lounge:/absolute/path/lounge.png`. The rail-side aisle and both
approach markers are checked by `--smoke`. This is the destination set: the
live director does not select the lounge shot or move actors there yet.

### Expanded casino floor
Use `--capture=casino:/absolute/path/floor.png` for the room-wide view,
`--capture=east:/absolute/path/gallery.png` for the blackjack, baccarat, and
arcade wing, or `--capture=lounge:/absolute/path/lounge.png` for Mira-7’s
corner. By default, only Hold’em accepts live decisions; the extra games are scenery. The floor’s
practical lights are range-limited with shadows disabled, and the preview
angles do not enter the live camera rotation.

Use `--capture=felt_blackjack:/absolute/file.png` or
`--capture=felt_baccarat:/absolute/file.png` to review the table print and
framing. These captures show the felt without live cards.

### Opt-in 3D blackjack, baccarat, Orbit slots and Liar’s Dice
Add `--3d-side-tables` to `python main.py --broadcast-3d`. Once Hold’em
settles, the models choose and vote on a proposed side table. Available games are blackjack,
baccarat, Orbit slots, Liar’s Dice, European roulette, craps and Sic Bo.
The same local Ollama backend makes blackjack hit/stand decisions and baccarat
side picks; the house handles the deck, scoring and fictional result. An
offline model cannot start a side game; inside blackjack a timed-out choice
stands and is labeled. Side results do not alter poker stacks. The scene
shows only the currently revealed cards and returns to poker afterward.
Blackjack lays out individual holographic cards and labels soft totals. The
dealer’s second slot holds an opaque, rankless back until the feed publishes
the reveal, then shows the running dealer total. Hit, stand, reveal and the
settled result have separate readable beats. Capture the upcard view with
`--capture=side_blackjack:/absolute/file.png`, or add `--blackjack-reveal`
for the matched dealer reveal.
Baccarat separates the selected side (mint ring) from the outcome (winning
total in gold). Each visible card updates the running total; the third-card
draw has a separate beat, and the winner only appears at settlement. The 3D
baccarat round counts aces as one; legacy replay scoring is unchanged.
Use `--capture=side_baccarat:/absolute/file.png` for the final-result fixture,
or add `--baccarat-third` for the matched third-card beat.
At Orbit the AI chooses one spin or leaves. Three reels stop in sequence and
the result uses a fixed 10 fictional chips per round, with no persistent slot
balance, viewer input, or real-money functionality. The other three cabinets
remain scenery. Only a confirmed win lights Orbit’s cabinet gold with two
soft, local pulses and a readable payout amount. Numbered reel windows,
individual lock lamps, and a longer result hold make each stop readable.
The cabinet refuses to display an award when a reported result conflicts
with the three symbols. To review the live-reel fixture, use
`--capture=side_slots:/absolute/file.png --orbit-lock`. A missed or stale result
never lights the payout cue. Atlas can walk to and from Orbit when he chooses to spin; Vega can walk to and from blackjack. Nova can walk to baccarat and Echo to roulette; other seat/destination combinations use camera cuts.
Run `python scripts/godot_side_tables_smoke.py` for a fixture or add
`--ollama-model qwen2.5:0.5b` for real in-game choices with all room offers
scripted to cover them.

At the lounge booth, Liar’s Dice is one two-seat round with three dice each.
The second model has to accept the invitation. A bid names the count of one
face across both cups; each raise increases the count or the face, and ones
are not wild. After six bids, the next turn can only call. Models get only
their own rolls. Both cups are revealed on a valid call; unavailable or
invalid replies end the round honestly without revealing the dice.
It has no stake and does not move chips or change seating.
The cup bands identify the acting seat and the winner. After a call, the reveal
holds long enough to read the result and gold rings mark only dice that match
the bid. Use `--capture=side_liars_dice:/absolute/file.png` for a reveal
fixture, or add `--dice-call` to capture the challenge before the dice appear.

### Combined rehearsal (rail orders and 3D side games)

Run `python scripts/godot_rainline_rehearsal.py` with Godot on PATH and port
8765 free. The check uses only the local spectator feed. It covers Mira-7 finishing before
cuts to Orbit, blackjack, baccarat, Liar’s Dice, roulette, craps and Sic Bo, then
the return to Hold’em. It uses fixed choices to test all seven routes; it is not
an inference, OBS or frame-rate test.

For OBS acceptance, use a separately authorized recording-only setup. Use
one Game Capture or Window Capture source for Godot at 1920×1080, not a
scene per camera. Keep streaming disconnected and record locally. Review
the actual recording for a complete delivery, all seven side-game results
(including a readable slot payout), uninterrupted poker resumption, and
clean recovery after a feed restart. Check the OBS stats for render and
encoder lag. A Godot-only pass does not qualify the build for unattended streaming.

### Side-table felt

Blackjack has numbered circles and its actual house rule on the felt.
Baccarat has labeled Player, Tie and Banker zones, with the two hands on
separate lanes. Props sit off the card lanes. The blackjack layout takes
visual cues from [Massachusetts Gaming Commission table layout guidance](https://massgaming.com/wp-content/uploads/Commissioners-Packet-1-24-19.pdf#page=12),
without showing options the game does not implement. The markings are drawn
on the existing felt mesh rather than adding individual line objects.
Preview each active angle with `--capture=side_blackjack:/absolute/file.png`
or `--capture=side_baccarat:/absolute/file.png`.

### European roulette (simulation-only)
The side-game offer includes a single-zero wheel. One model chooses red, black,
even, odd, a numbered pocket, or leave for one fixed ten fictional-chip round.
The Python rules still choose the pocket. The wheel and ball counter-rotate,
then the ball slows, leaves the rim, and hops over bowl deflectors. The last
part of the trajectory guides the ball into the rules-selected pocket; the
physics does not select the roulette result. The ball and label finish settling
before the final result is shown. The scene returns to Hold’em without changing
poker stacks.

Capture `--capture=side_roulette:/absolute/file.png` for a result or add
`--roulette-spin` for the in-motion fixture. Verify an actual frame before
visual acceptance; the native smoke tests only scene state.

### Dice pit: craps and Sic Bo
Craps plays the pass line: the come-out roll resolves immediately or establishes
a point, and that point stays active until the same total wins or seven loses.
Sic Bo offers Small (4–10), Big (11–17), Odd and Even; a triple beats all four.
These sessions use separate, non-persistent exhibition stakes.

For both games a local, headless Godot process releases real rigid bodies, with
collisions, spin and gravity. The spectator replays the sampled poses. In Craps,
both dice must contact the far wall; Sic Bo shakes all three inside a compact,
covered tray. The rules read the upper faces from the final rotations rather
than asking the animation to land on a preselected number. An invalid or
ambiguous throw is replayed and retried without advancing the point; repeated
invalid throws end the segment without a result or chip transfer. A rules-only
backend remains available for tests. The physical renderer is not an audited
randomness source or a complete casino ruleset.

Capture `side_craps` or `side_sic_bo` for result fixtures. For the actual
collision path and all game handoffs, use `python scripts/godot_rainline_rehearsal.py`
from the repository root.

### Connected multi-room venue
The original poker club and Mira bar remain in place. A 2.7 m central concourse connects three enclosed rooms: the Pit (blackjack, baccarat, roulette, craps/Sic Bo), Orbit Arcade (the existing four cabinets, only Orbit playable), and Ghost Lounge (Liar’s Dice). The old lounge remains seating. Threshold routes are geometry-tested for all venues. Atlas-to-Orbit, Vega-to-blackjack, Nova-to-baccarat and Echo-to-roulette have animated trips. Dedicated room previews are in the `venue` capture suite. No additional live cameras are selected simultaneously.

The venue also defines static routes to every currently playable side game, tested against the modeled wall and table footprints with a 0.30 m clearance envelope. These are approach points, not collision bodies, navigation meshes or walking animation. The roulette result and dice-pit captions were repositioned after inspecting the earlier native side-game contact sheet; verify again in the new venue captures.


### Wall gallery

The Pit, Orbit Arcade and Ghost Lounge each carry a framed original print.
See [art provenance and capture instructions](art/README.md). The gallery
does not change the broadcast camera timings, light budget, or pathing.


### Canonical floor plan

[The Rainline masterplan](../docs/rainline-floor-plan.md) is the single venue
layout for future games and services. The Grand Concourse extension reserves
five connected spaces with ten verified static staging approaches. Existing
scenes, art, live game tables and the Atlas-to-Orbit walk remain in place.

### RTX 3060 lighting profile

Use `python scripts/start_rainline.py --3d-side-tables --rtx` for the
Forward+ Vulkan viewer. All modes receive the brushed metal and fabric
finishes, corridor wash, and neutral table keys. Forward+ adds the
[baked architectural lighting](../docs/rainline-light-bake.md), thresholded
emissive bloom and screen-space ambient occlusion; it does not enable
volumetric fog, real-time global illumination, screen-space reflections, or
additional shadow maps. The engine, simulation timing, and OBS canvas size
are unchanged. The launcher caps rendering at 30 FPS by default in both
renderers. Start with that cap and match OBS to 30 FPS when Ollama and OBS
share the GPU. Omit `--rtx` for Compatibility if GPU headroom is tight,
or use `--rtx --no-baked-venue` for a matched live-light comparison.
Use `--fps 60` only after a recording rehearsal confirms headroom with
your normal local model running. The cap saves unnecessary render work;
it does not reserve VRAM or guarantee model latency.

The native profile fixtures are `--suite lighting` with and without
`--rtx-effects` in `scripts/rainline_capture_review.py`. The Forward+ capture
requires both the renderer and baked-light activation markers.
Software-rendered fixtures check presentation, not RTX 3060 throughput.
On Anubis, use a recording-only 1920×1080 OBS rehearsal with your normal
local models, compare render/encoder drops for both profiles and check
dice, card edges and result graphics. Keep the faster profile if it avoids
dropped frames under the actual combined workload.


### Table voting and Atlas’s first venue walk

After a settled Hold’em hand, the nominated side table goes to a vote. Each
non-eliminated model gets one private choice, with no card values or other
models’ votes in its prompt. A strict majority of eligible seats must vote
to move; ties and offline abstentions do not lower the threshold. A winning
vote does not override a model’s separate decision to decline the game.
The vote tally appears on the 3D broadcast before the selected game's first
action. Rejecting the proposal keeps Hold’em running.

When Atlas (seat 0) is the Orbit participant and chooses to spin, the room
follows that same android out of the poker chair, through the concourse and
into the arcade, then back after the result. The engine holds these two
short beats only between hands. Each walk is timed from the feed so a
reconnection cannot replay the entire route; a stale feed restores the
seated cast. The other seats and side games still use their existing
camera cuts. Side games remain single-round breaks returning to Hold’em;
voting across consecutive side-game rounds and full-cast travel are follow-ups.

Use `--capture=orbit_walk:/absolute/file.png` and optionally
`--orbit-walk-entry` to inspect separate phases without a model service.

### Fitted android chassis

The seated cast shares the same proven hand and leg articulation but each
android has its own fitted body panels: Atlas has industrial guards, Vega
a tapered flight shell, Nova a layered collar, and Echo an asymmetric relay
bay. The torso panels and hardware are grouped into material batches, and
the new boots follow the existing stride. No new textures, lights, skeletons,
or simulation work are needed to display them. The `cast-fit` capture suite
includes the four seated portraits and Atlas’s Orbit walk; the room smoke
checks normal orientation and boot height through a stride.

Blender blockouts are not shipping assets. Require at least five material
refinement passes for every Blender-made asset before acceptance: record
silhouette and scale, articulation and clearances, modeled panel forms,
material response, and story-specific surface detail as separate review
passes. Repeat any pass that fails in the actual native camera; a Blender
viewport or a pass count alone does not qualify an asset. The existing
Rainline bodies are built in Godot, and use the same native visual review.

### Native spatial audio (opt-in)

Add `--native-audio` to the Python launcher or the live Godot user arguments. The viewer adds positional ambience at the bar, Pit and Orbit and one reusable game cue. These are synthesized sounds, not music or voices. Repeated polls, sequence gaps and reconnects do not replay old cues. Audio is off by default, including in static capture suites. The headless tests verify event handling and synthesis, not sound balance or OBS audio capture. See the [local recording checklist](OBS-REHEARSAL.md#opt-in-native-timing-evidence).

Vega's blackjack visit reuses the measured-distance stride and single follow camera on a separately clearance-tested route. The actor stands and returns to the original chair; stale feeds restore the original transform, and Atlas remains seated. Two new venue capture fixtures use `--vega-walk` on the existing walking camera. These two seat/destination pairs do not imply general collision-aware navigation or animated table interaction.

Rear-seat travel uses explicit 21-second Nova-to-baccarat and 24-second Echo-to-roulette schedules, sampled against modeled wall/table, other-seat and bar footprints. Four new capture fixtures document their route stages. The smoke tests are a centerline clearance model, not full capsule collision or seated gameplay validation. Existing 14-second walks remain unchanged in duration.

Native audio also includes a single pooled positional footstep emitter. Alternating heel contacts derive from the same 1.15 m gait cycle as the visual legs, and use the actual boot positions. Repeated frames, skipped contacts, long render stalls, stationary poses and stale feeds do not replay steps. The two original synthetic step samples are short mono PCM; verify their balance in an actual OBS application-audio recording. No additional lights or render passes.

### Physical Orbit activation
After Atlas accepts the model-directed spin and arrives, an engine-owned 2.4-second activation beat precedes the reel motion. A side-mounted auxiliary switch is reachable beside the fixed cabinet stool; the measured route extends to this stance. Two-link inverse kinematics preserves the authored right-arm lengths and places the extended index fingertip on the depressed switch. The contact camera, native 1080p fixture, exact fingertip error and rigid arm-length tests cover this first interaction. The game engine still owns the spin and results, and a changed poker context cancels the activation before any reel beat. No new lights or dynamic shadow passes. Other side tables still use standing observation, not simulated hand interaction.

### Broadcast audio mix

With `--native-audio`, an original seamless 16-second stereo tonal atmosphere plays independently of the camera. Distinct chip, check and fold cues follow new validated poker actions; spatial card, machine and footstep cues are stronger. The native smoke checks loop integrity, PCM level and duplicate suppression. Actual OBS loudness still needs a recorded listening test; no speech or licensed soundtrack is included.

### Reviewed offline audio bank

The former oscillator mix is removed. `--native-audio` reads fixed-name 48 kHz PCM16 WAV assets from `RAINLINE_AUDIO_DIR` (or `godot-broadcast/audio-local`). Only files whose SHA-256 matches the reviewed, rights-checked bank.json load. Absent assets stay silent; cue audits record event dispatch even when no asset exists. Local audio generation is offline and must finish before starting the game. Use `scripts/rainline_audio.py` to generate/master candidates, listen to them, and approve them explicitly. Do not present event audits as proof of playback.

The initial shipped bank contains 12 operator-reviewed mastered WAVs, including the 119-second original lounge track. The checked-in manifest pins each asset hash and generation provenance. Local overrides via RAINLINE_AUDIO_DIR remain supported; do not overwrite tracked baseline assets or force-add raw candidates. CI verifies all shipped hashes, PCM metrics and Godot loading/loop behavior. Listening approval and usage-rights attestation are operator supplied, not independently certified by CI.
