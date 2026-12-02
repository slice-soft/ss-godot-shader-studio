// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/wind_grass_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type spatial;

render_mode cull_disabled;

uniform float blade_height: hint_range(0.05, 3.0, 0.01) = 0.6;
uniform vec3 player_position = vec3(0.0, -1000.0, 0.0);
uniform float push_radius: hint_range(0.0, 5.0, 0.01) = 1.2;
uniform float push_strength: hint_range(0.0, 2.0, 0.001) = 0.7;
uniform vec4 root_color: source_color = vec4(0.27, 0.47, 0.2, 1.0);
uniform vec4 tip_color: source_color = vec4(0.6, 0.8, 0.38, 1.0);
uniform float wind_scale: hint_range(0.0, 2.0, 0.001) = 0.35;
uniform float wind_speed: hint_range(0.0, 6.0, 0.01) = 1.8;
uniform float wind_strength: hint_range(0.0, 1.0, 0.001) = 0.18;

void vertex() {
	vec3 _t0 = VERTEX;
	float _t1 = VERTEX.x;
	float _t2 = VERTEX.y;
	float _t3 = VERTEX.z;
	vec3 _t4 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float _t5 = _t4.x;
	float _t6 = _t4.y;
	float _t7 = _t4.z;
	float _t8 = TIME;
	float _t9 = _t5 + _t7;
	float _t14 = _t8 * wind_speed;
	float _t17 = _t9 * wind_scale;
	float _t18 = _t17 + _t14;
	float _t19 = sin(_t18);
	float _t20 = _t19 * wind_strength;
	float _t21 = _t20 * 0.5;
	vec3 _t22 = vec3(_t20, 0.0, _t21);
	float _t23 = _t2 / blade_height;
	float _t24 = clamp(_t23, 0.0, 1.0);
	float _t25 = _t24 * _t24;
	vec3 _t26 = vec3(_t4) - vec3(player_position);
	float _t27 = _t26.x;
	float _t28 = _t26.y;
	float _t29 = _t26.z;
	vec3 _t30 = vec3(_t27, 0.0, _t29);
	float _t31 = length(_t30);
	vec3 _t32 = normalize(_t30);
	float _t33 = smoothstep(0.0, push_radius, _t31);
	float _t34 = 1.0 - _t33;
	float _t35 = _t34 * push_strength;
	vec3 _t36 = vec3(_t32) * _t35;
	vec3 _t37 = vec3(_t22) + vec3(_t36);
	vec3 _t38 = vec3(_t37) * _t25;
	VERTEX += _t38;
}

void fragment() {
	vec2 _t10 = UV;
	float _t11 = _t10.x;
	float _t12 = _t10.y;
	float _t13 = 1.0 - _t12;
	vec4 _t15 = mix(vec4(root_color), vec4(tip_color), _t13);
	vec3 _t16 = _t15.rgb;
	ALBEDO = _t16;
	ROUGHNESS = 0.9;
}
