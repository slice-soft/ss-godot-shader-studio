// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://shaders/screen_green.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type canvas_item;

uniform sampler2D _sgs_screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float green_hue: hint_range(0.0, 1.0, 0.01) = 0.33;
uniform float saturation: hint_range(0.0, 1.0, 0.01) = 1.0;

void fragment() {
	float _t0 = saturation;
	vec4 _t1 = texture(_sgs_screen_tex, SCREEN_UV);
	vec3 _t2 = _t1.rgb;
	float _t3 = _t1.r;
	float _t4 = _t1.g;
	float _t5 = _t1.b;
	float _t6 = _t1.a;
	vec4 _p__t7 = (_t2.g < _t2.b) ? vec4(_t2.bg, -1.0, 2.0/3.0) : vec4(_t2.gb, 0.0, -1.0/3.0);
	vec4 _q__t7 = (_t2.r < _p__t7.x) ? vec4(_p__t7.xyw, _t2.r) : vec4(_t2.r, _p__t7.yzx);
	float _d__t7 = _q__t7.x - min(_q__t7.w, _q__t7.y);
	vec3 _t7 = vec3(abs(_q__t7.z + (_q__t7.w - _q__t7.y) / (6.0 * _d__t7 + 1e-10)), _d__t7 / (_q__t7.x + 1e-10), _q__t7.x);
	float _t8 = _t7.x;
	float _t9 = _t7.y;
	float _t10 = _t7.z;
	float _t11 = _t10;
	float _t12 = green_hue;
	vec3 _t13 = vec3(_t12, _t0, _t11);
	vec3 _hsv_c__t14 = vec3(abs(_t13.x * 6.0 - 3.0) - 1.0, 2.0 - abs(_t13.x * 6.0 - 2.0), 2.0 - abs(_t13.x * 6.0 - 4.0));
	vec3 _t14 = ((clamp(_hsv_c__t14, 0.0, 1.0) - 1.0) * _t13.y + 1.0) * _t13.z;
	vec3 _t15 = _t14;
	COLOR = vec4(_t15, 1.0);
}
