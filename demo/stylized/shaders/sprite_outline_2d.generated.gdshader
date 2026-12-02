// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/stylized/graphs/sprite_outline_2d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type canvas_item;

uniform vec4 outline_color: source_color = vec4(0.14, 0.1, 0.12, 1.0);
uniform float outline_width: hint_range(0.0, 6.0, 0.01) = 3.0;

float _sgs_sprite_outline(sampler2D tex, vec2 uv, float width) {
	vec2 px = width / vec2(textureSize(tex, 0));
	float a = 0.0;
	a = max(a, texture(tex, uv + vec2(px.x, 0.0)).a);
	a = max(a, texture(tex, uv - vec2(px.x, 0.0)).a);
	a = max(a, texture(tex, uv + vec2(0.0, px.y)).a);
	a = max(a, texture(tex, uv - vec2(0.0, px.y)).a);
	a = max(a, texture(tex, uv + px * 0.7071).a);
	a = max(a, texture(tex, uv - px * 0.7071).a);
	a = max(a, texture(tex, uv + vec2(px.x, -px.y) * 0.7071).a);
	a = max(a, texture(tex, uv + vec2(-px.x, px.y) * 0.7071).a);
	return clamp(a - texture(tex, uv).a, 0.0, 1.0);
}

void fragment() {
	vec2 _t0 = UV;
	vec4 _t1 = texture(TEXTURE, UV);
	vec3 _t2 = _t1.rgb;
	float _t3 = _t1.r;
	float _t4 = _t1.g;
	float _t5 = _t1.b;
	float _t6 = _t1.a;
	float _t7 = _sgs_sprite_outline(TEXTURE, _t0, outline_width);
	float _t8 = outline_color.x;
	float _t9 = outline_color.y;
	float _t10 = outline_color.z;
	float _t11 = outline_color.w;
	vec3 _t12 = mix(vec3(outline_color.xyz), vec3(_t2), _t6);
	float _t13 = _t7 * _t11;
	float _t14 = max(_t6, _t13);
	vec4 _t15 = vec4(_t12, _t14);
	COLOR = _t15;
}
