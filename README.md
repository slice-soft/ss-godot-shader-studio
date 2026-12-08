<p align="center">
  <a href="https://shader-studio.abeki.studio"><img src=".github/assets/banner.png" alt="Shader Studio, a visual shader editor for Godot 4" width="100%"></a>
</p>

<p align="center">
  <a href="https://github.com/slice-soft/ss-godot-shader-studio/actions/workflows/ci.yml"><img src="https://github.com/slice-soft/ss-godot-shader-studio/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <img src="https://img.shields.io/badge/Godot-4.5%2B-478cbf?logo=godotengine&logoColor=white" alt="Godot 4.5+">
  <img src="https://img.shields.io/badge/pure-GDScript-355570" alt="Pure GDScript">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/slice-soft/ss-godot-shader-studio" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://shader-studio.abeki.studio">Website</a> ·
  <a href="https://docs.shader-studio.abeki.studio">Documentation</a> ·
  <a href="https://github.com/slice-soft/ss-godot-shader-studio/releases/latest">Download</a> ·
  <a href="https://discord.gg/fBY3phPJzV">Discord</a>
</p>

# Godot Shader Studio

Visual shader editor for Godot 4, built as a pure GDScript addon. Wire nodes, preview every step live, and compile the graph to a plain `.gdshader` you can read, commit and ship. Your game does not need the addon at runtime.

<p align="center">
  <img src=".github/assets/turntable.gif" alt="Lava, dissolve and hologram shaders made with Shader Studio" width="780">
</p>

## Overview

Godot Shader Studio is a standalone visual shader authoring tool for Godot 4. It is not a wrapper around Godot's built-in VisualShader. The addon ships its own graph model, type system, compiler, serializer, and editor UI.

All core logic is written in GDScript. No C++, no GDExtension, and no native build step.

![The Shader Studio editor with a hologram graph and its live preview](.github/assets/editor.jpg)

## Features

- Node-based shader authoring inside the Godot editor: 295 nodes in 27 categories ([node reference](https://docs.shader-studio.abeki.studio/en/reference/nodes/))
- Pure GDScript compiler pipeline with deterministic output
- Saveable graph assets with reusable subgraphs
- Built-in validation, compiler diagnostics, and preview tooling
- Support for multiple Godot shader domains

## Quick start

1. Download the latest `.zip` from [Releases](https://github.com/slice-soft/ss-godot-shader-studio/releases/latest) and extract it into your project's `addons/` folder, so you get `res://addons/ss_godot_shader_studio/plugin.cfg`.
2. Enable **Godot Shader Studio** in **Project Settings → Plugins**.
3. Open the **Shader Studio** tab, click **New**, and pick a domain.
4. Double-click the canvas to search for nodes, connect them, then **Save** and **Compile**.
5. Assign the generated `.gdshader` to a `ShaderMaterial`.

The full walkthrough is in [Getting started](https://docs.shader-studio.abeki.studio/en/guides/getting-started/).

## Stylized rendering

![Watercolor + line art, 3D](docs/stylized/img/watercolor_3d.jpg)

Toon lighting through a custom `light()`, inverted-hull outlines, depth/normal line art,
watercolor post-processing and fog — for 2D and 3D. See the
[demo](docs/stylized/watercolor-demo.md).

## Supported shader domains

| Domain | Status |
|--------|--------|
| `spatial` | ✅ |
| `canvas_item` | ✅ |
| `particles` | ✅ |
| `sky` | ✅ |
| `fog` | ✅ |
| `fullscreen / postprocess` | ✅ |

## File formats

| Extension | Description |
|-----------|-------------|
| `.gshadergraph` | Visual shader source file |
| `.gssubgraph` | Reusable subgraph asset |
| `.generated.gdshader` | Generated shader output |

## Installation

From a release (recommended): download the `.zip` from [Releases](https://github.com/slice-soft/ss-godot-shader-studio/releases/latest) and extract it into your project's `addons/` folder.

From source:

1. Copy `addons/ss_godot_shader_studio/` into your project's `addons/` folder.
2. Open Godot and enable the plugin in **Project Settings -> Plugins**.
3. Use the **Shader Studio** editor tab to create and edit shader graphs.

## Requirements

- Godot 4.5+

## Documentation

The user guide, editor tour and node reference live at **[docs.shader-studio.abeki.studio](https://docs.shader-studio.abeki.studio)**. The technical documents in this repository:

- [Architecture overview](docs/architecture/overview.md)
- [Compiler pipeline](docs/compiler/pipeline.md)
- [Graph format specification](docs/graph-format/gshadergraph-spec.md)
- [Node definition specification](docs/node-authoring/node-definition-spec.md)
- [Extreme validation examples](docs/examples/extreme-validation.md)
- [Stylized / NPR nodes](docs/stylized/npr-nodes.md)
- [Watercolor + line art demo (2D and 3D)](docs/stylized/watercolor-demo.md)
- [Roadmap](ROADMAP.md)

## Development

Run the editor once to refresh the script class cache, then execute the test runner:

```bash
godot --headless --editor --path . --quit
godot --headless --path . --script test/runner.gd
```

The suite includes `test_godot_shader_parser`, which spawns a headless Godot running `tools/verify_node_catalog.gd`: every node in every domain/stage it declares, plus every `.gshadergraph` in the project, is compiled by Shader Studio and then parsed by Godot itself. Any `SHADER ERROR` fails the suite. To run the sweep on its own (add `SGS_FILTER=vector` to narrow it, or drop `--headless` to also render each case on the GPU):

```bash
godot --headless --path . --script tools/verify_node_catalog.gd 2>&1 | grep -E "@@DONE|@@SGS_FAIL|SHADER ERROR"
```

A `SHADER ERROR` belongs to the closest preceding `@@CASE` line.

> The first command regenerates `.godot/global_script_class_cache.cfg`. It is required after adding any new file that declares a `class_name`. Skip it and the runner will fail with `"Could not find type"` errors.

## Release Flow

- Feature work lands in `release` through squash merges.
- Pushes to `release` create prereleases such as `ss_godot_shader_studio-v0.9.0-rc.1`.
- After validation, run the `Promote Release` workflow to open the promotion PR from `release` to `main`.
- Stable releases and downstream docs or landing updates only happen after the promotion merge into `main`.

## Community

- 💬 **Questions and chat:** [Abeki Studio Discord](https://discord.gg/fBY3phPJzV), channel `#support`
- 🐛 **Bugs, ideas and proposals:** [open an issue](https://github.com/slice-soft/ss-godot-shader-studio/issues/new/choose)
- 📜 **Governance:** the rules for every SliceSoft project live in [ss-community](https://github.com/slice-soft/ss-community)

## License

MIT. See [LICENSE](LICENSE).

*Part of [GameForge](https://gameforge.abeki.studio), open source Godot tools by [Abeki Studio](https://abeki.studio). Built by [SliceSoft](https://slicesoft.dev).*
