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
