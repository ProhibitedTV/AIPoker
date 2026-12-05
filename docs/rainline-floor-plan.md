# Rainline: canonical venue floor plan

**English** · [Español](rainline-floor-plan.es.md) · [Português (Brasil)](rainline-floor-plan.pt-BR.md)

One contiguous scene, one world coordinate system. Build future game,
character, sound, and architectural work inside this footprint. Do not fork
or duplicate the building just to introduce a room or a game.

The original poker stage and Mira-7’s bar stay put. The Pit, Orbit Arcade,
Ghost Lounge, the mounted artwork, and the approved Atlas-to-Orbit route
keep their world transforms. The former back wall now opens into the Grand
Concourse and five reserved rooms. The extension is about 22 m wide and 22 m
deep; no public doors or elevators are implied.

![Schematic of the room registry, not a gameplay screenshot](rainline-masterplan.svg)

| Stable ID | Purpose | What is live today |
| --- | --- | --- |
| Original hall | Hold’em, arrival floor and Mira-7 | Poker and rail service |
| `pit` | Table-game floor | Blackjack, Baccarat, Roulette, Craps, Sic Bo |
| `arcade` | Electronic games | Orbit |
| `ghost` | Bluff and strategy | Liar’s Dice |
| `salon` | Card variants | Two reserved baize bays for Omaha/draw |
| `switchyard` | Rotating games and exhibit floor | Two reserved bays |
| `vault` | Competitive and private-table staging | Two reserved bays |
| `house` | Staff, dealers and patron/service staging | Two reserved bays |
| `court` | Social and event endcap | Two reserved bays |

Reserved shells are scenery, not selectable games. The two table bays per
room have no new rules, patrons, pathfinding, or camera changes. Atlas still
walks his approved Orbit route; the new approaches are verified static
paths, not new cast movement.

## Where future issues land

Use the exact IDs and pad indices in
[`venue_masterplan.gd`](../godot-broadcast/venue_masterplan.gd). An issue
that adds a game, scripted approach, room-specific asset or spatial sound
must name its room, bay and required envelope. Do not reuse occupied live
table positions. All dimensions are in meters, with `x` across the venue,
`z` along the concourse and `y` up.

Keep the original concourse and door thresholds continuous. Register
furniture footprints before turning an approach into navigation. Native
smoke checks the full walk centerline to every reserved bay with a 0.42 m
radius, including through the old/new seam, existing walls, and furnishings.
If a request needs a geometry change beyond the footprint, revise this plan
before moving anything that already ships.

Inspect real Godot views using the `masterplan` capture suite in
`scripts/rainline_capture_review.py`. These review cameras are not used by
the live director. The arch shells add no new dynamic shadow maps, and the
existing 30 FPS viewer cap and optional RTX profile are unchanged. A native
capture does not rate performance on the RTX 3060 or in OBS.
