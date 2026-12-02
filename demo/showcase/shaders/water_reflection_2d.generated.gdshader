// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/water_reflection_2d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type canvas_item;

uniform sampler2D _sgs_screen_sampler : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float tint: hint_range(0.0, 1.0, 0.001) = 0.4;
uniform vec4 water_color: source_color = vec4(0.16, 0.4, 0.58, 1.0);
uniform float wave_amplitude: hint_range(0.0, 0.05, 0.001) = 0.0015;
uniform float wave_frequency: hint_range(0.0, 400.0, 0.01) = 160.0;
uniform float wave_speed: hint_range(0.0, 10.0, 0.01) = 2.5;

void fragment() {
	float _t0 = TIME;
	float _t1 = _t0 * wave_speed;
	vec2 _t2 = SCREEN_UV;
	float _t3 = _t2.x;
	float _t4 = _t2.y;
	float _t5 = dFdy(_t4);
	float _t6 = _t4 * wave_frequency;
	float _t7 = _t6 + _t1;
	float _t8 = sin(_t7);
	float _t9 = _t8 * wave_amplitude;
	float _t10 = _t3 + _t9;
	vec2 _t11 = UV;
	float _t12 = _t11.x;
	float _t13 = _t11.y;
	float _t14 = dFdy(_t13);
	float _t15 = _t5 / _t14;
	float _t16 = _t13 * _t15;
	float _t17 = _t16 * 2.0;
	float _t18 = _t4 - _t17;
	vec2 _t19 = vec2(_t10, _t18);
	vec4 _t20 = texture(_sgs_screen_sampler, _t19);
	vec3 _t21 = _t20.rgb;
	float _t22 = _t20.r;
	float _t23 = _t20.g;
	float _t24 = _t20.b;
	float _t25 = _t20.a;
	float _t26 = mix(tint, 1.0, _t13);
	float _t27 = _t26 * 0.85;
	vec4 _t28 = mix(vec4(_t20), vec4(water_color), _t27);
	vec3 _t29 = _t28.rgb;
	vec4 _t30 = vec4(_t29, 1.0);
	COLOR = _t30;
}
