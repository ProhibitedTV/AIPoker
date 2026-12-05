# Rainline architectural light-bake rehearsal

The native Godot bake covers the foyer, original game rooms, and Grand
Concourse extension. It reuses the running room's floors, walls, and
ceilings rather than making a second layout. Art faces, signs, reels, hands,
gaming surfaces and characters stay on their existing live paths. The
15 warm/cool wash lights only exist in the workshop; there are no new
runtime lamps. The normal launch stays unchanged.

## Generate and preview independently of a stream

1. Copy `scripts/rainline_bake_workshop` to a temporary directory outside the
   checkout. Never open the template in-place.
2. Stage the bake-only scene and layout fingerprint using Godot 4.7.2:
   `godot --headless --path godot-broadcast -- --stage-light-bake=/absolute/workshop/venue.tscn`.
3. Run the editor workshop with Vulkan:
   `godot --editor --disable-render-loop --rendering-method mobile --language en --path /absolute/workshop venue.tscn`.
   The workshop uses Godot's Bake Lightmaps command and also writes a
   self-contained `venue.res`; success logs `LIGHTMAP_BUNDLE: 0`.
4. Copy the resulting `venue.res` and `venue.sha256` to
   `godot-broadcast/local-bake/` (ignored by Git).
5. Use Forward+ to capture the same fixture twice, with and without
   `--preview-light-bake=res://local-bake/venue.res`. For example:

   ```text
   godot --path godot-broadcast --rendering-method forward_plus -- --rtx-effects --preview-light-bake=res://local-bake/venue.res --capture=art_salon:/absolute/after.png
   ```

The preview checks the layout fingerprint and receiver list before applying
a bake. Compatibility mode is unchanged and does not apply bake data.
Rebake after moving surfaces or changing the light palette. Review wall
edges, light leaks, art legibility and the table exposure before broadening.
Software Vulkan images verify visual behavior, not RTX 3060 throughput.
Measure OBS rendering/encoding drops and Ollama latency together before
considering the bake for a long broadcast.
