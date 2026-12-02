// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/depth_water_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type spatial;

uniform sampler2D _sgs_depth_fade_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 deep_color: source_color = vec4(0.04, 0.22, 0.42, 1.0);
uniform float depth_range: hint_range(0.01, 20.0, 0.01) = 2.5;
uniform vec4 foam_color: source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float foam_distance: hint_range(0.01, 4.0, 0.01) = 0.7;
uniform float foam_noise_scale: hint_range(0.0, 10.0, 0.01) = 2.5;
uniform float shallow_alpha: hint_range(0.0, 1.0, 0.001) = 0.45;
uniform vec4 shallow_color: source_color = vec4(0.36, 0.86, 0.8, 1.0);
uniform float wave_height: hint_range(0.0, 1.0, 0.001) = 0.06;
uniform float wave_scale: hint_range(0.0, 4.0, 0.01) = 0.6;
uniform float wave_speed: hint_range(0.0, 5.0, 0.01) = 1.2;

varying vec3 _v0;

vec2 _sgs_grad_hash(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

float _sgs_gradient_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = dot(_sgs_grad_hash(i), f);
	float b = dot(_sgs_grad_hash(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(_sgs_grad_hash(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(_sgs_grad_hash(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return clamp(mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.7071 + 0.5, 0.0, 1.0);
}

void vertex() {
	vec3 _t0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float _t1 = _t0.x;
	float _t2 = _t0.y;
	float _t3 = _t0.z;
	float _t4 = TIME;
	float _t5 = _t1 * wave_scale;
	float _t6 = _t3 * wave_scale;
	vec3 _t7 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	_v0 = _t7;
	float _t25 = _t4 * wave_speed;
	float _t26 = _t5 + _t25;
	float _t27 = _t6 - _t25;
	float _t28 = sin(_t26);
	float _t29 = sin(_t27);
	float _t30 = _t28 + _t29;
	float _t31 = _t30 * wave_height;
	vec3 _t32 = vec3(0.0, _t31, 0.0);
	VERTEX += _t32;
}

void fragment() {
	float _t8 = _v0.x;
	float _t9 = _v0.y;
	float _t10 = _v0.z;
	vec2 _t11 = vec2(_t8, _t10);
	float _t12 = TIME;
	vec2 _t13 = _t11 + vec2(0.06, 0.04) * _t12;
	float _df_raw__t14 = texture(_sgs_depth_fade_tex, SCREEN_UV).r;
	vec4 _df_view__t14 = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, _df_raw__t14, 1.0);
	float _df_scene__t14 = -_df_view__t14.z / _df_view__t14.w;
	float _df_surf__t14 = -VERTEX.z;
	float _t14 = clamp((_df_scene__t14 - _df_surf__t14 - 0.0) / max(depth_range, 0.001), 0.0, 1.0);
	vec4 _t15 = mix(vec4(shallow_color), vec4(deep_color), _t14);
	float _df_raw__t16 = texture(_sgs_depth_fade_tex, SCREEN_UV).r;
	vec4 _df_view__t16 = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, _df_raw__t16, 1.0);
	float _df_scene__t16 = -_df_view__t16.z / _df_view__t16.w;
	float _df_surf__t16 = -VERTEX.z;
	float _t16 = clamp((_df_scene__t16 - _df_surf__t16 - 0.0) / max(foam_distance, 0.001), 0.0, 1.0);
	float _t17 = 1.0 - _t16;
	float _t18 = _sgs_gradient_noise(_t13 * foam_noise_scale);
	float _t19 = _t18 * 0.6 + 0.5;
	float _t20 = step(_t19, _t17);
	vec4 _t21 = mix(vec4(_t15), vec4(foam_color), _t20);
	vec3 _t22 = _t21.rgb;
	float _t23 = mix(shallow_alpha, 0.95, _t14);
	float _t24 = max(_t23, _t20);
	ALBEDO = _t22;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	ALPHA = _t24;
}
