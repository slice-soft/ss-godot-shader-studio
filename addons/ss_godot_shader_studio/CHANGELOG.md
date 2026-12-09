# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [0.11.1](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.11.0...ss_godot_shader_studio-v0.11.1) (2026-12-09)


### Bug Fixes

* **editor:** show save-location hints in English ([#119](https://github.com/slice-soft/ss-godot-shader-studio/issues/119)) ([5157653](https://github.com/slice-soft/ss-godot-shader-studio/commit/5157653286fb4ca8d89a4ac232936b8ee5046dbc))

## [0.11.0](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.10.0...ss_godot_shader_studio-v0.11.0) (2026-12-02)


### Features

* **editor:** presets library in the node search ([#93](https://github.com/slice-soft/ss-godot-shader-studio/issues/93)) ([#94](https://github.com/slice-soft/ss-godot-shader-studio/issues/94)) ([eda3000](https://github.com/slice-soft/ss-godot-shader-studio/commit/eda300078093b614ca89552f0a11f0ca86ebfea0))
* **nodes:** Custom Function with vector inputs and result ([#87](https://github.com/slice-soft/ss-godot-shader-studio/issues/87)) ([#88](https://github.com/slice-soft/ss-godot-shader-studio/issues/88)) ([d1d5f31](https://github.com/slice-soft/ss-godot-shader-studio/commit/d1d5f31c97a66ff35f21934f79c43d651f690b48))
* **nodes:** Voronoi 3D, Ridged FBM and Domain Warp noises ([#91](https://github.com/slice-soft/ss-godot-shader-studio/issues/91)) ([#92](https://github.com/slice-soft/ss-godot-shader-studio/issues/92)) ([d061dcc](https://github.com/slice-soft/ss-godot-shader-studio/commit/d061dcce647bdff80e2d7566c72c0f89c53dca1e))
* **preview:** R/G/B/Alpha/UV views in the main preview ([#82](https://github.com/slice-soft/ss-godot-shader-studio/issues/82)) ([#83](https://github.com/slice-soft/ss-godot-shader-studio/issues/83)) ([9eefcbb](https://github.com/slice-soft/ss-godot-shader-studio/commit/9eefcbbaab2e603e61120d86d1481a70393c3ada))
* **preview:** show sky and fog graphs in the main preview ([#85](https://github.com/slice-soft/ss-godot-shader-studio/issues/85)) ([#86](https://github.com/slice-soft/ss-godot-shader-studio/issues/86)) ([f457712](https://github.com/slice-soft/ss-godot-shader-studio/commit/f4577126700b0a72d60d3bf3f9d915ecb9b72f87))


### Bug Fixes

* **graph:** one source of truth for the document name ([#96](https://github.com/slice-soft/ss-godot-shader-studio/issues/96)) ([#97](https://github.com/slice-soft/ss-godot-shader-studio/issues/97)) ([e00dcfa](https://github.com/slice-soft/ss-godot-shader-studio/commit/e00dcfac7cfed2cb3916ef76764a2b7e686013e8))
* **validation:** each output node may appear once per graph ([#80](https://github.com/slice-soft/ss-godot-shader-studio/issues/80)) ([#81](https://github.com/slice-soft/ss-godot-shader-studio/issues/81)) ([d8ed3d3](https://github.com/slice-soft/ss-godot-shader-studio/commit/d8ed3d32cca889763d9fbcd65cb0d4d0f2e560d3))

## [0.10.0](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.9.0...ss_godot_shader_studio-v0.10.0) (2026-12-02)


### Features

* **compiler:** custom light() stage for spatial and canvas_item ([#38](https://github.com/slice-soft/ss-godot-shader-studio/issues/38)) ([#48](https://github.com/slice-soft/ss-godot-shader-studio/issues/48)) ([276050b](https://github.com/slice-soft/ss-godot-shader-studio/commit/276050b63942942237301ca0903b1ce44a9dc151))
* **compiler:** infer vertex stage for stage-agnostic nodes ([#36](https://github.com/slice-soft/ss-godot-shader-studio/issues/36)) ([#42](https://github.com/slice-soft/ss-godot-shader-studio/issues/42)) ([c259661](https://github.com/slice-soft/ss-godot-shader-studio/commit/c259661b3f7e028429ccbecb6f5b589325bcad0e))
* **editor:** live preview inside each node ([63039dc](https://github.com/slice-soft/ss-godot-shader-studio/commit/63039dccb3c9018401c6ecf94511cd57aa41867f))
* **editor:** live preview inside each node ([#63](https://github.com/slice-soft/ss-godot-shader-studio/issues/63)) ([#66](https://github.com/slice-soft/ss-godot-shader-studio/issues/66)) ([63039dc](https://github.com/slice-soft/ss-godot-shader-studio/commit/63039dccb3c9018401c6ecf94511cd57aa41867f))
* **nodes:** Color Ramp and Float Curve with inline editors ([#64](https://github.com/slice-soft/ss-godot-shader-studio/issues/64)) ([#67](https://github.com/slice-soft/ss-godot-shader-studio/issues/67)) ([8e4744a](https://github.com/slice-soft/ss-godot-shader-studio/commit/8e4744aed105f4c7036fb8b0f87f861e7cec0625))
* **nodes:** stylized NPR node pack for 2D and 3D ([#39](https://github.com/slice-soft/ss-godot-shader-studio/issues/39)) ([#49](https://github.com/slice-soft/ss-godot-shader-studio/issues/49)) ([7dfc7ea](https://github.com/slice-soft/ss-godot-shader-studio/commit/7dfc7ea0d4ef878090045c4049af43479a3366d1))
* **nodes:** vec2/vec3/color arithmetic nodes ([#44](https://github.com/slice-soft/ss-godot-shader-studio/issues/44)) ([#45](https://github.com/slice-soft/ss-godot-shader-studio/issues/45)) ([c967fa6](https://github.com/slice-soft/ss-godot-shader-studio/commit/c967fa60353e45bc2ed87f11fec7e69335978a87))
* per-graph render_mode support ([#37](https://github.com/slice-soft/ss-godot-shader-studio/issues/37)) ([#43](https://github.com/slice-soft/ss-godot-shader-studio/issues/43)) ([879ad3a](https://github.com/slice-soft/ss-godot-shader-studio/commit/879ad3ad89b2f5b2b9ee8915db3b7d96a2c7dfe0))
* **showcase:** Game Boy, beach, depth water, dissolve, wind, interactive fog examples ([#55](https://github.com/slice-soft/ss-godot-shader-studio/issues/55)) ([#56](https://github.com/slice-soft/ss-godot-shader-studio/issues/56)) ([ed8d85b](https://github.com/slice-soft/ss-godot-shader-studio/commit/ed8d85bd708daf22151205aefb32f3a14360cd23))


### Bug Fixes

* **compiler:** every node and connection verified, bugs fixed ([#65](https://github.com/slice-soft/ss-godot-shader-studio/issues/65)) ([#68](https://github.com/slice-soft/ss-godot-shader-studio/issues/68)) ([e072558](https://github.com/slice-soft/ss-godot-shader-studio/commit/e0725589d6d56c2e670a8fcfab349a7149fccefa))
* **compiler:** omit unconnected optional output assignments ([#35](https://github.com/slice-soft/ss-godot-shader-studio/issues/35)) ([#41](https://github.com/slice-soft/ss-godot-shader-studio/issues/41)) ([5e3604e](https://github.com/slice-soft/ss-godot-shader-studio/commit/5e3604e9198376f710a411d241679497bf485624))
* **editor:** keep inline port values when a graph is opened ([#53](https://github.com/slice-soft/ss-godot-shader-studio/issues/53)) ([#54](https://github.com/slice-soft/ss-godot-shader-studio/issues/54)) ([b0b61ff](https://github.com/slice-soft/ss-godot-shader-studio/commit/b0b61ffff1552c2552d2ab10c44f192075d47acb))
* **nodes:** make every catalog node compile in Godot ([#46](https://github.com/slice-soft/ss-godot-shader-studio/issues/46)) ([#47](https://github.com/slice-soft/ss-godot-shader-studio/issues/47)) ([4a8bc73](https://github.com/slice-soft/ss-godot-shader-studio/commit/4a8bc7349b24643f280a620ca771dc1e16d6c0fd))

## [0.9.0](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.8.0...ss_godot_shader_studio-v0.9.0) (2026-07-24)


### Features

* add controls to preview ([#13](https://github.com/slice-soft/ss-godot-shader-studio/issues/13)) ([98144dc](https://github.com/slice-soft/ss-godot-shader-studio/commit/98144dc86c04b6d67663b35908bace629c69c3a0))

## [0.8.0](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.7.0...ss_godot_shader_studio-v0.8.0) (2026-04-13)


### Features

* core stage varyings and domain validation ([#8](https://github.com/slice-soft/ss-godot-shader-studio/issues/8)) ([d7fbe9b](https://github.com/slice-soft/ss-godot-shader-studio/commit/d7fbe9b8b0f8726fe5a06b4271ded2214b307dee))
* editor inline parameters and search ([#9](https://github.com/slice-soft/ss-godot-shader-studio/issues/9)) ([495cac9](https://github.com/slice-soft/ss-godot-shader-studio/commit/495cac96a0a10bcaac8ff3720dd79efde9d1e399))
* examples extreme validation assets ([#10](https://github.com/slice-soft/ss-godot-shader-studio/issues/10)) ([e93f8df](https://github.com/slice-soft/ss-godot-shader-studio/commit/e93f8df9086f61d5a774d7468319c7572424c285))
* **registry:** split stdlib into modular node catalogs ([#6](https://github.com/slice-soft/ss-godot-shader-studio/issues/6)) ([cd0de95](https://github.com/slice-soft/ss-godot-shader-studio/commit/cd0de95a034c7079f5a64e51433cc9a3dcb51310))

## [0.7.0](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.6.0...ss_godot_shader_studio-v0.7.0) (2026-04-10)


### Features

* shader studio editor hardening ([#4](https://github.com/slice-soft/ss-godot-shader-studio/issues/4)) ([fcc51af](https://github.com/slice-soft/ss-godot-shader-studio/commit/fcc51af98109ada217486e6de1d4d5d6e9099980))

## [0.6.0](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.5.0...ss_godot_shader_studio-v0.6.0) (2026-04-10)


### Features

* pure gdscript migration ([#1](https://github.com/slice-soft/ss-godot-shader-studio/issues/1)) ([a835f1b](https://github.com/slice-soft/ss-godot-shader-studio/commit/a835f1b344c45c0c361ee5528f486d4eaf4cda7b))
* pure gdscript migration ([#2](https://github.com/slice-soft/ss-godot-shader-studio/issues/2)) ([b3d415b](https://github.com/slice-soft/ss-godot-shader-studio/commit/b3d415b77e18244ec4cd7e18a7cbde5afcbdbea1))

## [0.5.0] — 2026-04-10

### Added
- Unit test suite covering TypeSystem, ShaderGraphDocument, ValidationEngine, IRBuilder, and ShaderGraphCompiler (Phase E)
- Lightweight GDScript test framework (`test/framework/test_case.gd`)
- CI/CD via GitHub Actions: tests run on every push and pull request to `main`
- Release workflow: tag `v*.*.*` builds release zip and publishes to GitHub Releases
- Addon packaging script (`scripts/package_addon.sh`) — produces installable zip for Godot Asset Library

---

## [0.4.0] — 2026-04-10

### Added
- `canvas_item` shader backend + domain nodes: `output/canvas_item`, `input/canvas_texture`, `input/canvas_vertex`
- `particles` shader backend: `output/particles` → `start()` / `process()` functions; particle input nodes (velocity, color, index, lifetime, random)
- `sky` shader backend: `output/sky` → `sky()` function; eye direction, sun direction/color/energy, camera position inputs
- `fog` shader backend: `output/fog` → `fog()` function; world position, view direction, sky color inputs
- `fullscreen` / postprocess backend: `output/fullscreen` → compiles as `shader_type canvas_item`
- Advanced effect nodes: Triplanar, Fresnel, Value Noise, Dither, Dissolve, Toon Ramp, Normal Blend (`effects/*` category)
- Screen texture access: `input/screen_texture` with `hint_screen_texture` auto-uniform
- Depth texture access: `input/depth_texture` with `hint_depth_texture` auto-uniform
- Vertex offset node: `output/vertex_offset` — writes `VERTEX +=` in the vertex stage
- 2D preview panel — canvas_item / particles shaders route to a 2D SubViewport; 3D preview gains UV, R/G/B/Alpha channel visualization modes
- Helper function system: `ShaderNodeDefinition.helper_functions[]` deduped by IRBuilder, emitted before shader stages
- Auto-uniform system: `ShaderNodeDefinition.auto_uniform` for hint-annotated built-in samplers
- Extended domain support on existing input nodes: `input/uv`, `input/screen_uv`, `input/uv2`, `input/vertex_color`, `input/frag_coord`

---

## [0.3.0] — 2026-04-09

### Added
- Visual validation overlay: red / yellow title bars on nodes with errors or warnings
- Parameters panel: "Parameters" tab in the inspector; lists all `parameter/*` nodes and lets you rename them; uniforms emitted automatically on compile
- Subgraph system: `.gssubgraph` domain, `subgraph/input` + `subgraph/output` nodes, inline IR expansion in compiler; "New Subgraph" toolbar button; `.gssubgraph` import plugin
- Subgraph file picker: `subgraph_path` property → `…` button opens `EditorFileDialog` inside the node inspector
- Custom Function Node: `utility/custom_function` with inline GLSL body using `{a}` / `{b}` / `{c}` / `{d}` placeholders; `TextEdit` in inspector with syntax hint
- Deterministic compiler output: same graph always produces identical `.gdshader`
- Shader regenerated automatically on save
- Comment / frame nodes in canvas: Ctrl+G wraps selection in a `GraphFrame`
- Reroute nodes: `utility/reroute`, compact pass-through widget, transparent in IR
- Multi-select, copy/paste, duplicate: Ctrl+C / Ctrl+V / Ctrl+D

---

## [0.2.0] — 2026-04-09

### Added
- Godot addon `plugin.cfg` and `plugin.gd`
- Main editor dock registered in Godot editor
- `GraphCanvasController` — creates visual nodes, handles GraphEdit connections
- `NodeSearchController` — popup to search and add nodes by name or keyword
- `NodeInspectorController` — properties panel for the selected node
- `ToolbarController` — compile, save, open commands
- `GraphFileManager` — save / load `.gshadergraph`; generate `.generated.gdshader`
- `CompilerOutputPanel` — display compiler errors and warnings
- Preview viewport — shader applied to a sphere / cube / plane in a 3D SubViewport
- `EditorImportPlugin` for `.gshadergraph` files
- Undo / redo for all graph operations

---

## [0.1.0] — 2026-04-08

### Added
- Repository structure and addon skeleton
- `ShaderGraphDocument` — graph root resource
- `ShaderGraphNodeInstance` — node in a document
- `ShaderGraphEdge` — connection between ports
- `SGSTypes` — shader type enum, stage and domain bitfield constants, cast types
- `TypeSystem` — type ↔ GLSL string, component counts, compatibility and cast rules
- `ShaderNodeDefinition` — reusable node type definition (ports as `Array[Dictionary]`)
- `NodeRegistry` — Engine singleton catalog of all node definitions
- `ValidationEngine` — 5 passes: structural, typing, stage, cycle, output presence
- `IRBuilder` — graph → topologically ordered IR (Kahn's algorithm)
- `ShaderGraphCompiler` — IR → `.gdshader` (spatial backend)
- `GraphSerializer` — save / load `.gshadergraph` as JSON
- `StdlibRegistration` — 30+ base nodes registered at startup
- Architecture documentation, compiler pipeline spec, graph format spec, node authoring guide
