# Watercolor + line art demo (2D and 3D)

The look from Kai's *"How to create a watercolor effect and line art in Blender"*
(toon shading, inverted-hull outlines, line art, watercolor compositing) rebuilt with
Shader Studio graphs — once for 3D and once for 2D, using only generic nodes
(see [Stylized / NPR nodes](npr-nodes.md)).

| | Without post-process | With post-process |
| --- | --- | --- |
| 3D | ![3D raw](img/watercolor_3d_no_post.jpg) | ![3D watercolor](img/watercolor_3d.jpg) |
| 2D | ![2D raw](img/watercolor_2d_no_post.jpg) | ![2D watercolor](img/watercolor_2d.jpg) |

Open `demo/stylized/watercolor_3d.tscn` or `demo/stylized/watercolor_2d.tscn` and press
F6. Every graph lives in `demo/stylized/graphs/` and can be opened in Shader Studio.

## Graphs

| Graph | Domain | Blender step it replaces | Key nodes |
| --- | --- | --- | --- |
| `toon_watercolor_3d` | spatial + `light()` | Toon shader (Shader to RGB + Color Ramp) | Half Lambert × Attenuation → Toon Band → mix(Shadow Tint, white); Paper Grain → Pigment Density on albedo |
| `inverted_hull_outline_3d` | spatial, `cull_front, unshaded` | Inverted hull (Solidify + flipped normals) | Inverted Hull Offset → Vertex Offset; used as `next_pass` |
| `lineart_watercolor_post_3d` | spatial full-screen quad | Line Art modifier + compositing | Depth Edges + Normal Edges (ink), Kuwahara + Sobel → Watercolor Pigment, Paper Grain, UV Wobble |
| `fog_volume_3d` | fog | — (mist) | FBM Noise 3D drifting over world position, SDF edge falloff |
| `watercolor_post_2d` | fullscreen | Compositing | UV Wobble (stepped "boil"), Kuwahara, Sobel, Watercolor Pigment, Paper Grain |
| `sprite_outline_2d` | canvas_item | Line art on sprites | Sprite Outline over `TEXTURE` |
| `toon_light_2d` | canvas_item + `light()` | Toon shader for Light2D | Light2D Color × Energy → Toon Band (PointLight2D falloff becomes hard rings) |
| `fog_layer_2d` | canvas_item | — (mist) | Panner → FBM → smoothstep wisps, vertical fade |

## Using it in a game

- **3D**: give materials the toon shader and set the outline shader as `next_pass`.
  For line art, add a `MeshInstance3D` with a 2×2 `QuadMesh` (flip faces,
  `extra_cull_margin` high) as a child of the camera using the post shader. Volumetric
  fog must be enabled in the `Environment` for the fog volume.
- **2D**: put a `ColorRect` (full rect, mouse filter *Ignore*) with the post shader on a
  `CanvasLayer` above the game. Fog layers are plain `ColorRect`s with the fog shader;
  scroll them with parallax for depth. The toon light material goes on anything that
  should react to `Light2D` in bands.

## Regenerating

```bash
godot --headless --editor --path . --script tools/generate_stylized_examples.gd
SCENE=res://demo/stylized/watercolor_3d.tscn OUT=docs/stylized/img/watercolor_3d.png \
  godot --path . --script tools/capture_scene.gd
```

`test/unit/test_stylized_examples.gd` fails when a committed `.generated.gdshader` no
longer matches the compiler output, so stale demos are caught by CI.

> Running the generator headless prints `Condition "!actions.custom_samplers.has(...)"`
> for the sprite outline shader. It comes from Godot's dummy renderer when a built-in
> texture (`TEXTURE`) is passed to a function; real renderers compile it cleanly.
