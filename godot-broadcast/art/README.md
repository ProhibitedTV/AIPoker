# Rainline wall gallery

| Title | Location | File |
| --- | --- | --- |
| The Gilded Wheel | The Pit | `gilded-wheel.webp` |
| Orbit After Dark | Orbit Arcade | `orbit-after-dark.webp` |
| Ghost Frequency | Ghost Lounge | `ghost-frequency.webp` |

These are original, AI-generated illustrations made for Rainline with OpenAI
image generation. They were generated as a single three-panel atlas without
reference images, third-party assets, branding, or game logos. For game use,
each equal panel was cropped at its native aspect ratio, stripped of metadata
and encoded as WebP. The printed titles are authored separately in Godot.
The frame meshes were made in Godot, not Blender.

The 512×1024 panels use filtering and mipmaps, sit flush against their venue
walls, and add no lights or collision. The wall check measures the entire
frame and plaque against sconce footprints and leaves clearance above the
base trim and below Ghost Lounge lettering. Furniture footprints are checked
separately. Wide venue frames are still inspected in addition to these
detail shots. The game uses a slight emissive lift
for print legibility in the darker rooms. Review them with
`python scripts/rainline_capture_review.py --godot godot --project godot-broadcast --output /tmp/rainline-gallery --suite gallery --contact-sheet`.

Source atlas SHA-256:

`1ceece2374ebd435fac83301d6e1fa2a42702653f0d84efde086700304c2c63a`

Packaged assets (SHA-256):

```text
1ab70cdd84721037ed827fde2c3dbf3883ce42606c651475575d78ff88f12901  ghost-frequency.webp
e889905f531a79ada7db54adb37b7c88f029a6cdacc23d023737c7705279b4d7  gilded-wheel.webp
c90d56e5e2b5c76f9091cbfcf610b249614fb4ad8d73e5e2deedf7ae3f466854  orbit-after-dark.webp
```

## Whole-venue placement plan

The established Pit, Orbit Arcade and Ghost Lounge keep their existing
works and clearances. Six additional original OpenAI-generated square prints
extend the collection into the arrival lounge and reserved wing.

| Zone | Work | Placement intent |
| --- | --- | --- |
| Original hall | The Night Dealer | Reception-side wall; keep the poker table’s Rainline marquee as the live backdrop |
| High Card Salon | Amber Hand | Warm end-wall focal point separate from the brass wall fins |
| Switchyard | Signal Exchange | Cyan and copper opposite the room’s console panels; keep the game bays open |
| Black Vault | Vault Iris | Separate dark artwork wall, not layered over the red vault hardware |
| House Operations | Night Shift | Smaller technical print, off the console wall so work reads first |
| Skyline Court | Skyline Nocturne | Side feature beyond the skyline motif, leaving the central vista intact |
| Concourse and doors | None | Quiet surfaces and uninterrupted signage; no gallery clutter at thresholds |

Room anchors are in `venue_art_curator.gd`; the venue map remains
[`venue_masterplan.gd`](../venue_masterplan.gd). The new prints were
cropped from a separately generated six-panel atlas without reference
images or third-party assets. Each uses a 512×512 source crop; all six share
the existing frame and title system. Add a piece only where it has a role,
has clear space around it, and survives the native view along the approach.

Run the `collection` capture suite for the six placement shots. Review
`gallery`, `venue` and `masterplan` for the earlier prints and normal
room views. These art views are static fixtures, never automatic broadcast cuts.

Collection source atlas SHA-256:

`77569d231f9811652fd5a711245b350e523b365a106d55633064bbb12037247f`

Packaged collection assets (SHA-256):

```text
30f97b55c01b47ee02bccb7a7398e847844fb795c1e3f7606c462f191aa7fc77  night-dealer.webp
70b4c6665df29f148da85e8d4b294220ce77b729d575b256cab2b77b94b81d27  amber-hand.webp
0aa240244ee5241210c84c32369ee182a707629ba946683773d713753416f807  signal-exchange.webp
f48f92575b49f17238b76539fab43a5d6d7a62042816fbc5746d178c4e695af5  vault-iris.webp
50c8ba9e9eddc9cc4295b21b9f6c04f638c0c3f9da2bda7bc3d918985cd7df4a  night-shift.webp
b678968079a4b5e0aacb1f68a1e656db00cb818b6d84424ac21bb727ea37691f  skyline-nocturne.webp
```
