# Changelog

## [0.11.0-rc.1](https://github.com/slice-soft/ss-godot-shader-studio/compare/ss_godot_shader_studio-v0.10.0...ss_godot_shader_studio-v0.11.0-rc.1) (2026-12-02)


### Features

* add controls to preview ([#13](https://github.com/slice-soft/ss-godot-shader-studio/issues/13)) ([98144dc](https://github.com/slice-soft/ss-godot-shader-studio/commit/98144dc86c04b6d67663b35908bace629c69c3a0))
* **compiler:** custom light() stage for spatial and canvas_item ([#38](https://github.com/slice-soft/ss-godot-shader-studio/issues/38)) ([#48](https://github.com/slice-soft/ss-godot-shader-studio/issues/48)) ([276050b](https://github.com/slice-soft/ss-godot-shader-studio/commit/276050b63942942237301ca0903b1ce44a9dc151))
* **compiler:** infer vertex stage for stage-agnostic nodes ([#36](https://github.com/slice-soft/ss-godot-shader-studio/issues/36)) ([#42](https://github.com/slice-soft/ss-godot-shader-studio/issues/42)) ([c259661](https://github.com/slice-soft/ss-godot-shader-studio/commit/c259661b3f7e028429ccbecb6f5b589325bcad0e))
* core stage varyings and domain validation ([#8](https://github.com/slice-soft/ss-godot-shader-studio/issues/8)) ([d7fbe9b](https://github.com/slice-soft/ss-godot-shader-studio/commit/d7fbe9b8b0f8726fe5a06b4271ded2214b307dee))
* editor inline parameters and search ([#9](https://github.com/slice-soft/ss-godot-shader-studio/issues/9)) ([495cac9](https://github.com/slice-soft/ss-godot-shader-studio/commit/495cac96a0a10bcaac8ff3720dd79efde9d1e399))
* **editor:** live preview inside each node ([63039dc](https://github.com/slice-soft/ss-godot-shader-studio/commit/63039dccb3c9018401c6ecf94511cd57aa41867f))
* **editor:** live preview inside each node ([#63](https://github.com/slice-soft/ss-godot-shader-studio/issues/63)) ([#66](https://github.com/slice-soft/ss-godot-shader-studio/issues/66)) ([63039dc](https://github.com/slice-soft/ss-godot-shader-studio/commit/63039dccb3c9018401c6ecf94511cd57aa41867f))
* examples extreme validation assets ([#10](https://github.com/slice-soft/ss-godot-shader-studio/issues/10)) ([e93f8df](https://github.com/slice-soft/ss-godot-shader-studio/commit/e93f8df9086f61d5a774d7468319c7572424c285))
* **nodes:** Color Ramp and Float Curve with inline editors ([#64](https://github.com/slice-soft/ss-godot-shader-studio/issues/64)) ([#67](https://github.com/slice-soft/ss-godot-shader-studio/issues/67)) ([8e4744a](https://github.com/slice-soft/ss-godot-shader-studio/commit/8e4744aed105f4c7036fb8b0f87f861e7cec0625))
* **nodes:** stylized NPR node pack for 2D and 3D ([#39](https://github.com/slice-soft/ss-godot-shader-studio/issues/39)) ([#49](https://github.com/slice-soft/ss-godot-shader-studio/issues/49)) ([7dfc7ea](https://github.com/slice-soft/ss-godot-shader-studio/commit/7dfc7ea0d4ef878090045c4049af43479a3366d1))
* **nodes:** vec2/vec3/color arithmetic nodes ([#44](https://github.com/slice-soft/ss-godot-shader-studio/issues/44)) ([#45](https://github.com/slice-soft/ss-godot-shader-studio/issues/45)) ([c967fa6](https://github.com/slice-soft/ss-godot-shader-studio/commit/c967fa60353e45bc2ed87f11fec7e69335978a87))
* per-graph render_mode support ([#37](https://github.com/slice-soft/ss-godot-shader-studio/issues/37)) ([#43](https://github.com/slice-soft/ss-godot-shader-studio/issues/43)) ([879ad3a](https://github.com/slice-soft/ss-godot-shader-studio/commit/879ad3ad89b2f5b2b9ee8915db3b7d96a2c7dfe0))
* pure gdscript migration ([#1](https://github.com/slice-soft/ss-godot-shader-studio/issues/1)) ([a835f1b](https://github.com/slice-soft/ss-godot-shader-studio/commit/a835f1b344c45c0c361ee5528f486d4eaf4cda7b))
* pure gdscript migration ([#2](https://github.com/slice-soft/ss-godot-shader-studio/issues/2)) ([b3d415b](https://github.com/slice-soft/ss-godot-shader-studio/commit/b3d415b77e18244ec4cd7e18a7cbde5afcbdbea1))
* **registry:** split stdlib into modular node catalogs ([#6](https://github.com/slice-soft/ss-godot-shader-studio/issues/6)) ([cd0de95](https://github.com/slice-soft/ss-godot-shader-studio/commit/cd0de95a034c7079f5a64e51433cc9a3dcb51310))
* shader studio editor hardening ([#4](https://github.com/slice-soft/ss-godot-shader-studio/issues/4)) ([fcc51af](https://github.com/slice-soft/ss-godot-shader-studio/commit/fcc51af98109ada217486e6de1d4d5d6e9099980))
* **showcase:** Game Boy, beach, depth water, dissolve, wind, interactive fog examples ([#55](https://github.com/slice-soft/ss-godot-shader-studio/issues/55)) ([#56](https://github.com/slice-soft/ss-godot-shader-studio/issues/56)) ([ed8d85b](https://github.com/slice-soft/ss-godot-shader-studio/commit/ed8d85bd708daf22151205aefb32f3a14360cd23))


### Bug Fixes

* **compiler:** every node and connection verified, bugs fixed ([#65](https://github.com/slice-soft/ss-godot-shader-studio/issues/65)) ([#68](https://github.com/slice-soft/ss-godot-shader-studio/issues/68)) ([e072558](https://github.com/slice-soft/ss-godot-shader-studio/commit/e0725589d6d56c2e670a8fcfab349a7149fccefa))
* **compiler:** omit unconnected optional output assignments ([#35](https://github.com/slice-soft/ss-godot-shader-studio/issues/35)) ([#41](https://github.com/slice-soft/ss-godot-shader-studio/issues/41)) ([5e3604e](https://github.com/slice-soft/ss-godot-shader-studio/commit/5e3604e9198376f710a411d241679497bf485624))
* **editor:** keep inline port values when a graph is opened ([#53](https://github.com/slice-soft/ss-godot-shader-studio/issues/53)) ([#54](https://github.com/slice-soft/ss-godot-shader-studio/issues/54)) ([b0b61ff](https://github.com/slice-soft/ss-godot-shader-studio/commit/b0b61ffff1552c2552d2ab10c44f192075d47acb))
* **nodes:** make every catalog node compile in Godot ([#46](https://github.com/slice-soft/ss-godot-shader-studio/issues/46)) ([#47](https://github.com/slice-soft/ss-godot-shader-studio/issues/47)) ([4a8bc73](https://github.com/slice-soft/ss-godot-shader-studio/commit/4a8bc7349b24643f280a620ca771dc1e16d6c0fd))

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
