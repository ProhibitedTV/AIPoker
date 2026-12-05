# Rainline architectural light bake

**English** · [Español](rainline-light-bake.es.md) · [Português (Brasil)](rainline-light-bake.pt-BR.md)

Forward+ (`python scripts/start_rainline.py --rtx`) applies the bundled
Godot LightmapGI data to 56 static floors, walls, and ceilings. The placed
art, signs, slots, cards, tables, cast and their dynamic lights keep their
existing paths. The extra 20 wash sources exist only in the offline
workshop. The broadcast does not create these lights or enable real-time
GI. The lighter corridor uses localized fill rather than raising the
whole venue's exposure.

The Compatibility renderer is unchanged. Use `--rtx --no-baked-venue`
to compare against live-only architectural lighting without changing
other Forward+ effects. If the shipped bake is missing or does not match
the layout, the normal Forward+ launch warns and continues with live
lighting; native CI demands that the bundle load successfully.

## Rebuild away from a live stream

1. Copy `scripts/rainline_bake_workshop` to a temporary directory outside
   the checkout. Never open the template in-place.
2. Generate the bake-only scene and layout fingerprint with Godot 4.7.2:
   `godot --headless --path godot-broadcast -- --stage-light-bake=/absolute/workshop/venue.tscn`.
3. Run the editor workshop using Vulkan:
   `godot --editor --disable-render-loop --rendering-method mobile --language en --path /absolute/workshop venue.tscn`.
   The workshop activates Godot's Bake Lightmaps tool. Success prints
   `LIGHTMAP_BUNDLE: 0`, and `venue.res` is a self-contained bundle.
4. Put `venue.res` and `venue.sha256` in `godot-broadcast/local-bake/`
   (ignored). Preview it with
   `--preview-light-bake=res://local-bake/venue.res` after Godot's `--`.
5. Compare Grand Concourse, the Pit and the art rooms from identical
   cameras. Inspect floor exposure, seams, dark-room thresholds, table
   readability and unchanged animated signs. Once accepted, copy those
   same two files as `godot-broadcast/lighting/rainline.res` and
   `godot-broadcast/lighting/rainline.sha256`.

Software Vulkan validates visual behavior, not RTX 3060 performance.
Anubis qualification remains a recording-only OBS run with a resident
Ollama model. Compare the 30 FPS capped presets, render/encode drops and
model responsiveness before considering 60 FPS.
