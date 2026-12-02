// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/stylized/graphs/toon_light_2d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type canvas_item;

uniform float band_softness: hint_range(0.0, 1.0, 0.001) = 0.15;
uniform float bands: hint_range(0.0, 6.0, 0.01) = 3.0;

float _sgs_toon_band(float value, float steps, float softness) {
	float n = max(floor(steps), 2.0);
	float x = clamp(value, 0.0, 1.0) * n;
	float i = min(floor(x), n - 1.0);
	float w = clamp(softness, 0.0001, 1.0);
	float up = i < n - 1.0 ? smoothstep(1.0 - w, 1.0, x - i) : 0.0;
	return (i + up) / (n - 1.0);
}

void fragment() {
}

void light() {
	vec4 _t0 = LIGHT_COLOR;
	float _t1 = LIGHT_ENERGY;
	vec3 _t2 = LIGHT_COLOR.rgb * LIGHT_COLOR.a * LIGHT_ENERGY;
	vec3 _t3 = NORMAL;
	vec4 _t4 = COLOR;
	vec3 _t5 = LIGHT_VERTEX;
	float _t6 = _t4.x;
	float _t7 = _t4.y;
	float _t8 = _t4.z;
	float _t9 = _t4.w;
	vec3 _t10 = _t4.rgb;
	float _t11 = dot(_t2, vec3(0.2126, 0.7152, 0.0722));
	float _t12 = _sgs_toon_band(_t11, bands, band_softness);
	float _t13 = max(_t11, 0.001);
	float _t14 = _t12 / _t13;
	vec3 _t15 = vec3(_t2) * _t14;
	vec3 _t16 = vec3(_t10) * vec3(_t15);
	vec4 _t17 = vec4(_t16, _t9);
	LIGHT = _t17;
}
