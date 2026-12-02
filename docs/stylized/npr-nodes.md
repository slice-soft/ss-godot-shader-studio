# Stylized / NPR nodes

Building blocks for painterly looks — watercolor, ink line art, toon — that work the
same way in **2D** (`canvas_item`, `fullscreen`) and **3D** (`spatial`).

## Samplers

Godot's shading language has no local sampler variables, so texture sources are
*alias* nodes: their output is the sampler itself, referenced by name.

| Node | Output | Domains | Notes |
| --- | --- | --- | --- |
| `sampler/screen` | screen texture | spatial, canvas_item, fullscreen | `hint_screen_texture, filter_linear_mipmap` (LOD sampling works) |
| `sampler/depth` | depth buffer | spatial | `hint_depth_texture` |
| `sampler/normal_roughness` | normal-roughness buffer | spatial | Forward+ only |
| `sampler/canvas_texture` | `TEXTURE` | canvas_item, fullscreen | the sprite's own texture |
| `screen/linear_depth` | float | spatial | view-space distance from a depth sampler |

Any `Texture2D Parameter` can be plugged where a sampler is expected. An unconnected
texture input is a validation error (`E018`).

## Filters and edges

All of them take `tex` + `uv` and derive the texel size from `textureSize()`, so they
need no viewport-size input.

| Node | Use |
| --- | --- |
| `filter/blur` | 9-tap blur, radius in pixels (colour bleeding) |
| `filter/kuwahara` | painterly flattening, radius 1–4 |
| `edge/sobel` | luminance edges of any texture (line art in 2D or on the screen) |
| `edge/depth` | silhouettes from the depth buffer (3D) |
| `edge/normal` | creases from the normal buffer (3D) |
| `edge/sprite_outline` | alpha outline mask around a sprite (needs transparent padding) |

## Noise

`noise/gradient`, `noise/fbm` (2D) and `noise/gradient_3d`, `noise/fbm_3d` (world or
fog-volume space) return values in `[0, 1]`. `noise/voronoi` returns distance, edge
(F2 − F1) and a per-cell random value.

## Watercolor helpers

| Node | What it does |
| --- | --- |
| `stylize/uv_wobble` | offsets UVs with gradient noise — hand-drawn wobble, animated with `time` |
| `stylize/paper_grain` | paper-like grain mask |
| `stylize/pigment_density` | Bousseau et al. 2006 colour model: `C' = C − (C − C²)(d − 1)`; `d > 1` darkens like stacked pigment, `d < 1` dilutes |
| `stylize/watercolor` | pigment density driven by an edge mask (edge darkening) and a grain mask (granulation) |

## 3D outlines and post-process

- `outline/hull_offset` (vertex) → `Vertex Offset`: inverted-hull outline. Use it in a
  second material (`next_pass`) with render modes `cull_front, unshaded`.
  `screen_constant = 1` keeps the width constant on screen.
- `postprocess/fullscreen_quad` → `output/clip_position`: turns a 2×2 `QuadMesh` in
  front of the camera into a full-screen pass, so depth/normal edges can be applied as
  a post-process in 3D.

## Recipe: 2D watercolor post-process

`sampler/screen` + `input/screen_uv` → `stylize/uv_wobble` → `filter/kuwahara` (colour)
and `edge/sobel` (edges) → `stylize/watercolor` with `stylize/paper_grain` as grain →
multiply by a paper tint → `output/fullscreen`. Put the `ColorRect` on a `CanvasLayer`
above the scene.
