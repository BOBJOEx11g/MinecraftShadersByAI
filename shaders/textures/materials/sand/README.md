# Sand material assets

This directory contains the Ground080 material maps from AmbientCG:

- `albedo.png`
- `normal.png` — OpenGL tangent-space convention (+Y green channel)
- `roughness.png`
- `height.png`
- `ao.png`

Source: https://ambientcg.com/view?id=Ground080
Licence: CC0 1.0 Universal.

The terrain shader selects this material through `block.properties`, samples the maps through Iris custom textures, and applies parallax occlusion mapping plus normal/roughness/AO shading. Parallax is a fragment effect and does not yet change the block silhouette or depth.
