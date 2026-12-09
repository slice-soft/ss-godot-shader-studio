# Changelog

## [0.11.1-rc.1](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.11.0...ss_godot_shader_studio-v0.11.1-rc.1) (2026-12-08)


### Bug Fixes

* **editor:** show save-location hints in English ([#119](https://github.com/slice-soft/ss-godot-shader-studio/issues/119)) ([5157653](https://github.com/slice-soft/ss-godot-shader-studio/commit/5157653286fb4ca8d89a4ac232936b8ee5046dbc))

## [0.11.0-rc.2](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.11.0-rc.1...ss_godot_shader_studio-v0.11.0-rc.2) (2026-12-02)


### Features

* **editor:** presets library in the node search ([#93](https://github.com/slice-soft/ss-godot-shader-studio/issues/93)) ([#94](https://github.com/slice-soft/ss-godot-shader-studio/issues/94)) ([eda3000](https://github.com/slice-soft/ss-godot-shader-studio/commit/eda300078093b614ca89552f0a11f0ca86ebfea0))
* **nodes:** Custom Function with vector inputs and result ([#87](https://github.com/slice-soft/ss-godot-shader-studio/issues/87)) ([#88](https://github.com/slice-soft/ss-godot-shader-studio/issues/88)) ([d1d5f31](https://github.com/slice-soft/ss-godot-shader-studio/commit/d1d5f31c97a66ff35f21934f79c43d651f690b48))
* **nodes:** Voronoi 3D, Ridged FBM and Domain Warp noises ([#91](https://github.com/slice-soft/ss-godot-shader-studio/issues/91)) ([#92](https://github.com/slice-soft/ss-godot-shader-studio/issues/92)) ([d061dcc](https://github.com/slice-soft/ss-godot-shader-studio/commit/d061dcce647bdff80e2d7566c72c0f89c53dca1e))
* **preview:** show sky and fog graphs in the main preview ([#85](https://github.com/slice-soft/ss-godot-shader-studio/issues/85)) ([#86](https://github.com/slice-soft/ss-godot-shader-studio/issues/86)) ([f457712](https://github.com/slice-soft/ss-godot-shader-studio/commit/f4577126700b0a72d60d3bf3f9d915ecb9b72f87))


### Bug Fixes

* **graph:** one source of truth for the document name ([#96](https://github.com/slice-soft/ss-godot-shader-studio/issues/96)) ([#97](https://github.com/slice-soft/ss-godot-shader-studio/issues/97)) ([e00dcfa](https://github.com/slice-soft/ss-godot-shader-studio/commit/e00dcfac7cfed2cb3916ef76764a2b7e686013e8))

## [0.11.0-rc.1](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.10.0...ss_godot_shader_studio-v0.11.0-rc.1) (2026-12-02)


### Features

* **preview:** R/G/B/Alpha/UV views in the main preview ([#82](https://github.com/slice-soft/ss-godot-shader-studio/issues/82)) ([#83](https://github.com/slice-soft/ss-godot-shader-studio/issues/83)) ([9eefcbb](https://github.com/slice-soft/ss-godot-shader-studio/commit/9eefcbbaab2e603e61120d86d1481a70393c3ada))


### Bug Fixes

* **validation:** each output node may appear once per graph ([#80](https://github.com/slice-soft/ss-godot-shader-studio/issues/80)) ([#81](https://github.com/slice-soft/ss-godot-shader-studio/issues/81)) ([d8ed3d3](https://github.com/slice-soft/ss-godot-shader-studio/commit/d8ed3d32cca889763d9fbcd65cb0d4d0f2e560d3))

## [0.10.0-rc.2](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.10.0-rc.1...ss_godot_shader_studio-v0.10.0-rc.2) (2026-12-02)


### Features

* **editor:** live preview inside each node ([63039dc](https://github.com/slice-soft/ss-godot-shader-studio/commit/63039dccb3c9018401c6ecf94511cd57aa41867f))
* **editor:** live preview inside each node ([#63](https://github.com/slice-soft/ss-godot-shader-studio/issues/63)) ([#66](https://github.com/slice-soft/ss-godot-shader-studio/issues/66)) ([63039dc](https://github.com/slice-soft/ss-godot-shader-studio/commit/63039dccb3c9018401c6ecf94511cd57aa41867f))
* **nodes:** Color Ramp and Float Curve with inline editors ([#64](https://github.com/slice-soft/ss-godot-shader-studio/issues/64)) ([#67](https://github.com/slice-soft/ss-godot-shader-studio/issues/67)) ([8e4744a](https://github.com/slice-soft/ss-godot-shader-studio/commit/8e4744aed105f4c7036fb8b0f87f861e7cec0625))


### Bug Fixes

* **compiler:** every node and connection verified, bugs fixed ([#65](https://github.com/slice-soft/ss-godot-shader-studio/issues/65)) ([#68](https://github.com/slice-soft/ss-godot-shader-studio/issues/68)) ([e072558](https://github.com/slice-soft/ss-godot-shader-studio/commit/e0725589d6d56c2e670a8fcfab349a7149fccefa))

## [0.10.0-rc.1](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.9.0...ss_godot_shader_studio-v0.10.0-rc.1) (2026-12-02)


### Features

* **compiler:** custom light() stage for spatial and canvas_item ([#38](https://github.com/slice-soft/ss-godot-shader-studio/issues/38)) ([#48](https://github.com/slice-soft/ss-godot-shader-studio/issues/48)) ([276050b](https://github.com/slice-soft/ss-godot-shader-studio/commit/276050b63942942237301ca0903b1ce44a9dc151))
* **compiler:** infer vertex stage for stage-agnostic nodes ([#36](https://github.com/slice-soft/ss-godot-shader-studio/issues/36)) ([#42](https://github.com/slice-soft/ss-godot-shader-studio/issues/42)) ([c259661](https://github.com/slice-soft/ss-godot-shader-studio/commit/c259661b3f7e028429ccbecb6f5b589325bcad0e))
* **nodes:** stylized NPR node pack for 2D and 3D ([#39](https://github.com/slice-soft/ss-godot-shader-studio/issues/39)) ([#49](https://github.com/slice-soft/ss-godot-shader-studio/issues/49)) ([7dfc7ea](https://github.com/slice-soft/ss-godot-shader-studio/commit/7dfc7ea0d4ef878090045c4049af43479a3366d1))
* **nodes:** vec2/vec3/color arithmetic nodes ([#44](https://github.com/slice-soft/ss-godot-shader-studio/issues/44)) ([#45](https://github.com/slice-soft/ss-godot-shader-studio/issues/45)) ([c967fa6](https://github.com/slice-soft/ss-godot-shader-studio/commit/c967fa60353e45bc2ed87f11fec7e69335978a87))
* per-graph render_mode support ([#37](https://github.com/slice-soft/ss-godot-shader-studio/issues/37)) ([#43](https://github.com/slice-soft/ss-godot-shader-studio/issues/43)) ([879ad3a](https://github.com/slice-soft/ss-godot-shader-studio/commit/879ad3ad89b2f5b2b9ee8915db3b7d96a2c7dfe0))
* **showcase:** Game Boy, beach, depth water, dissolve, wind, interactive fog examples ([#55](https://github.com/slice-soft/ss-godot-shader-studio/issues/55)) ([#56](https://github.com/slice-soft/ss-godot-shader-studio/issues/56)) ([ed8d85b](https://github.com/slice-soft/ss-godot-shader-studio/commit/ed8d85bd708daf22151205aefb32f3a14360cd23))


### Bug Fixes

* **compiler:** omit unconnected optional output assignments ([#35](https://github.com/slice-soft/ss-godot-shader-studio/issues/35)) ([#41](https://github.com/slice-soft/ss-godot-shader-studio/issues/41)) ([5e3604e](https://github.com/slice-soft/ss-godot-shader-studio/commit/5e3604e9198376f710a411d241679497bf485624))
* **editor:** keep inline port values when a graph is opened ([#53](https://github.com/slice-soft/ss-godot-shader-studio/issues/53)) ([#54](https://github.com/slice-soft/ss-godot-shader-studio/issues/54)) ([b0b61ff](https://github.com/slice-soft/ss-godot-shader-studio/commit/b0b61ffff1552c2552d2ab10c44f192075d47acb))
* **nodes:** make every catalog node compile in Godot ([#46](https://github.com/slice-soft/ss-godot-shader-studio/issues/46)) ([#47](https://github.com/slice-soft/ss-godot-shader-studio/issues/47)) ([4a8bc73](https://github.com/slice-soft/ss-godot-shader-studio/commit/4a8bc7349b24643f280a620ca771dc1e16d6c0fd))
