# Native Rainline 3D review packs

The production renderer is the Godot Rainline room, not the retired browser
presentation. Capture native fixture evidence on every visual pass that changes
camera composition, cards, characters, the casino floor, service, or game cues.

From the repository root, on a 1920×1080 display:

```sh
python scripts/rainline_capture_review.py --godot godot --project godot-broadcast --output artifacts/rainline-review --suite side-games --contact-sheet
```

Install Pillow if using contact sheets (`python -m pip install Pillow`).
Use `--suite all --extras` for all 47 existing angles and variants. The classic
suite remains the default for historical matched reviews. `--sheet` still
accepts a directory with before/after subdirectories; specify the same suite
used for both capture runs.

The side-game pack contains blackjack upcard/reveal, baccarat third-card/final,
Orbit locked reels/win, roulette spin/result, craps and Sic Bo roll/result, and Liar's Dice call/reveal. The all suite adds poker wide, each
pocket, board, showdown, every cast and hand close-up, bar/service, felt and
casino-floor shots.

Each successful run writes a manifest with actual PNG dimensions, SHA-256,
Godot version, git revision and dirty-tree status where available, capture angle
and variant flags. Each PNG is produced in a fresh temporary directory; stale
files cannot pass a failed capture. A missing manifest means the pack is not
complete. The hash verifies artifact identity, not image quality.

## Acceptance checklist

- At 1080p and 320×180, check card rank/suit legibility, unoccluded captions,
  correct acting seat, lane scores, selection vs outcome, and sealed cards/dice.
- Check third-card and reveal frames against their matched pre-reveal frames.
- Check real game handoff and stale-feed behavior with
  `python scripts/godot_rainline_rehearsal.py` (separate from screenshots).
- Inspect actual native imagery and record observed defects. Do not substitute
  concept art, headless state tests, or screenshot dimensions for visual review.
- For production performance, run an isolated recording-only 1080p OBS soak on
  the target GPU. Check render/encoder loss and scene-dependent frame times.
  No streaming, model service, or real stakes are required for this review.

Use `--suite venue` for the four architectural previews: concourse, Pit, Orbit Arcade, Ghost Lounge. The main casino wide camera remains inside the original poker club. Check threshold widths, game and furniture occlusion, local light falloff and signage from the actual images.

### Architectural finish pass
Review the matched `venue` and `lighting` suites after the room finish changes. Inspect the new cladding, ceiling/cove framing, carpet-edge inlays and Ghost Lounge banquette and console. Compare with the pre-change native artifact from run 47478357885; retain the same cameras and verify the seven route approaches. The detail geometry is static and grouped into eight instanced mesh batches, with no additional light nodes or shadow passes. Native software captures do not qualify RTX 3060 frame rate.
