// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/gameboy_screen.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type canvas_item;

uniform sampler2D _sgs_screen_sampler : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float brightness: hint_range(0.0, 2.0, 0.001) = 1.0;
uniform float contrast: hint_range(0.0, 4.0, 0.01) = 1.6;
uniform vec4 dark: source_color = vec4(0.2, 0.41, 0.34, 1.0);
uniform vec4 darkest: source_color = vec4(0.03, 0.09, 0.13, 1.0);
uniform float dither_spread: hint_range(0.0, 1.0, 0.001) = 0.25;
uniform float grid_strength: hint_range(0.0, 1.0, 0.001) = 0.2;
uniform vec4 light: source_color = vec4(0.53, 0.75, 0.44, 1.0);
uniform vec4 lightest: source_color = vec4(0.88, 0.97, 0.82, 1.0);
uniform float pixel_height: hint_range(16.0, 480.0, 0.01) = 144.0;
uniform float pixel_width: hint_range(16.0, 640.0, 0.01) = 160.0;
uniform float softness_lod: hint_range(0.0, 6.0, 0.01) = 2.0;

float _sgs_bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}
float _sgs_bayer4(vec2 a) {
	return _sgs_bayer2(a * 0.5) * 0.25 + _sgs_bayer2(a);
}

vec3 _sgs_palette4(float v, vec3 c0, vec3 c1, vec3 c2, vec3 c3) {
	float i = floor(clamp(v, 0.0, 1.0) * 3.0 + 0.5);
	return i < 0.5 ? c0 : (i < 1.5 ? c1 : (i < 2.5 ? c2 : c3));
}

void fragment() {
	vec2 _t0 = SCREEN_UV;
	vec2 _sgs_px_res__t1 = max(vec2(pixel_width, pixel_height), vec2(1.0));
	vec2 _sgs_px__t1 = _t0 * _sgs_px_res__t1;
	vec2 _t2 = floor(_sgs_px__t1);
	vec2 _t3 = fract(_sgs_px__t1);
	vec2 _t1 = (_t2 + 0.5) / _sgs_px_res__t1;
	vec2 _sgs_pg__t4 = step(vec2(1.0 - 0.12), _t3);
	float _t4 = max(_sgs_pg__t4.x, _sgs_pg__t4.y);
	vec4 _t5 = textureLod(_sgs_screen_sampler, _t1, softness_lod);
	vec3 _t6 = _t5.rgb;
	float _t7 = _t5.r;
	float _t8 = _t5.g;
	float _t9 = _t5.b;
	float _t10 = _t5.a;
	vec3 _t11 = (_t6 - 0.5) * max(contrast, 0.0) + 0.5;
	float _t12 = dot(_t11, vec3(0.2126, 0.7152, 0.0722));
	float _t13 = _t12 * brightness;
	float _t14 = _t13 + (_sgs_bayer4(_t2) - 0.5) * dither_spread;
	float _t15 = _t4 * grid_strength;
	float _t16 = 1.0 - _t15;
	vec3 _t17 = _sgs_palette4(_t14, vec4(darkest).rgb, vec4(dark).rgb, vec4(light).rgb, vec4(lightest).rgb);
	vec3 _t18 = vec3(_t17) * _t16;
	COLOR = vec4(_t18, 1.0);
}
