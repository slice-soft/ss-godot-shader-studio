// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/hologram_shield_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type spatial;

render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float intensity: hint_range(0.0, 5.0, 0.01) = 1.4;
uniform float line_density: hint_range(0.0, 60.0, 0.01) = 14.0;
uniform float rim_power: hint_range(0.1, 8.0, 0.01) = 2.5;
uniform float scroll_speed: hint_range(-5.0, 5.0, 0.01) = 0.8;
uniform vec4 shield_color: source_color = vec4(0.3, 0.8, 1.0, 1.0);

varying vec3 _v0;

void vertex() {
	vec3 _t6 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	_v0 = _t6;
}

void fragment() {
	float _t0 = TIME;
	float _t1 = _t0 * scroll_speed;
	vec3 _t2 = NORMAL;
	vec3 _t3 = VIEW;
	float _t4 = pow(1.0 - clamp(dot(normalize(_t3), normalize(_t2)), 0.0, 1.0), rim_power);
	float _t5 = _t4 + 0.05;
	float _t7 = _v0.x;
	float _t8 = _v0.y;
	float _t9 = _v0.z;
	float _t10 = _t8 * line_density;
	float _t11 = _t10 - _t1;
	float _t12 = fract(_t11);
	float _t13 = smoothstep(0.75, 1.0, _t12);
	float _t14 = _t13 * 0.35;
	float _t15 = _t5 + _t14;
	float _t16 = _t15 * intensity;
	vec4 _t17 = vec4(shield_color) * _t16;
	vec3 _t18 = _t17.rgb;
	ALBEDO = _t18;
}
