# Shader showcase (2D + 3D)

General-purpose examples beyond the watercolor pack, all built only from catalog
nodes. Sources live in `demo/showcase/graphs/*.gshadergraph` (open them in the
Shader Studio panel); the compiled shaders and the two interactive scenes are
regenerated with:

```sh
godot --headless --editor --path . --script tools/generate_showcase_examples.gd
```

| Graph | Domain | What it shows |
|---|---|---|
| `gameboy_screen` | fullscreen | Pixel grid (`uv/pixelate`), contrast, 4×4 Bayer dither, 4-colour palette, LCD grid. Works over 2D and, on a `CanvasLayer`, over a 3D camera. |
| `beach_terrain_3d` | spatial | Height blend: wet sand at the waterline → sand → grass → rock, with noisy borders. |
| `depth_water_3d` | spatial | Colour by water depth (`camera/depth_fade`), noisy shore foam, vertex waves. |
| `dissolve_3d` | spatial | FBM dissolve with a glowing edge; uses `alpha_scissor`, so it stays opaque and keeps shadows. |
| `wind_grass_3d` | spatial | Vertex wind sway plus blades bending away from `player_position`. |
| `hologram_shield_3d` | spatial | Additive fresnel rim and scrolling scan lines. |
| `fog_interactive_3d` | fog | Drifting volumetric wisps that part around `clear_center` (the player). |
| `water_reflection_2d` | canvas_item | Mirrors what is above the rect, with ripples. The mirror line comes from screen derivatives, so it needs no script. |
| `dissolve_sprite_2d` | canvas_item | Sprite dissolve with a burning edge. |
| `lava_ramp_3d` | spatial | FBM noise shaped by a **Float Curve** and coloured by a 4-stop **Color Ramp**, which also drives emission. |

## Interactive scenes

`demo/showcase/showcase_3d.tscn`: WASD move, Shift run, Space jump, Q/E or right-drag
to rotate, wheel to zoom, **F** shield, **R** dissolve the statues,
**1/2/3** none / Game Boy / watercolor + line art.

`demo/showcase/showcase_2d.tscn`: arrows or A/D move, Space jump, **R** dissolve,
**1/2/3** none / Game Boy / watercolor.

| | |
|---|---|
| ![island](img/island_3d.jpg) | ![water](img/depth_water_3d.jpg) |
| ![fog and shield](img/fog_shield_3d.jpg) | ![watercolor + dissolve](img/watercolor_3d.jpg) |
| ![game boy 3d](img/gameboy_3d.jpg) | ![game boy 2d](img/gameboy_2d.jpg) |
| ![reflection 2d](img/reflection_2d.jpg) | |

## New nodes

- `uv/pixelate`: snaps UVs to a W×H pixel grid. Returns the pixel-centre UV, the integer pixel coordinate and the UV inside the cell.
- `effects/bayer_dither`: adds a 4×4 ordered-dither offset to a value.
- `image/palette_4`: maps 0..1 to one of four colours.
- `effects/pixel_grid`: LCD / screen-door mask from the cell UV.
- `output/spatial` gains an optional **Alpha Scissor** port (`ALPHA_SCISSOR_THRESHOLD`).
- `color/color_ramp`: Blender-style gradient. Maps `Fac` (0..1) to a colour across any number of stops,
  with Linear, Ease or Constant interpolation. Edited inline: click the bar to add a stop, drag a handle
  to move it, right-click to remove it, pick its colour below the bar.
- `math/float_curve`: remaps a float through a curve of points (Smooth = monotone cubic, never
  overshoots; or Linear). Edited inline: drag points, click to add, right-click to remove.

| Lava (`lava_ramp_3d`) | Inline editors |
|---|---|
| ![lava](img/lava_ramp_3d.jpg) | ![ramp and curve editors](img/ramp_curve_editors.jpg) |

## Fixes

`camera/depth_fade` used to return only the fragment's distance to the camera.
It now returns *scene depth − surface depth* (linearised with
`INV_PROJECTION_MATRIX`), which shoreline foam and soft particles need.

`tools/capture_scene.gd` accepts `SET="prop=value;…"` to configure the scene root
before capturing (e.g. `SET="post_mode=1"`).
