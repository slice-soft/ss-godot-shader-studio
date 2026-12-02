// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/lava_ramp_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type spatial;

uniform float flow_speed: hint_range(0.0, 0.5, 0.001) = 0.04;
uniform float glow: hint_range(0.0, 8.0, 0.01) = 2.5;
uniform float noise_scale: hint_range(0.5, 16.0, 0.01) = 4.0;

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

float _sgs_fbm(vec2 p, float octaves, float lacunarity, float gain) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int i = 0; i < 8; i++) {
		if (float(i) >= octaves) {
			break;
		}
		sum += amp * _sgs_gradient_noise(p);
		norm += amp;
		p = p * lacunarity + vec2(17.13, 9.71);
		amp *= gain;
	}
	return sum / max(norm, 0.00001);
}

void fragment() {
	vec2 _t0 = UV;
	float _t1 = TIME;
	float _t2 = _t1 * flow_speed;
	vec2 _t3 = _t0 + vec2(1.0, 0.35) * _t2;
	float _t4 = _sgs_fbm(_t3 * noise_scale, 5.0, 2.0, 0.5);
	float _t5 = 0.0;
	float _fc_t0__t5 = clamp((_t4 - 0.0) / 0.5, 0.0, 1.0);
	_t5 = mix(_t5, (2.0*_fc_t0__t5*_fc_t0__t5*_fc_t0__t5 - 3.0*_fc_t0__t5*_fc_t0__t5 + 1.0) * 0.0 + (_fc_t0__t5*_fc_t0__t5*_fc_t0__t5 - 2.0*_fc_t0__t5*_fc_t0__t5 + _fc_t0__t5) * 0.0032 + (-2.0*_fc_t0__t5*_fc_t0__t5*_fc_t0__t5 + 3.0*_fc_t0__t5*_fc_t0__t5) * 0.03 + (_fc_t0__t5*_fc_t0__t5*_fc_t0__t5 - _fc_t0__t5*_fc_t0__t5) * 0.0899, step(0.0, _t4));
	float _fc_t1__t5 = clamp((_t4 - 0.5) / 0.14, 0.0, 1.0);
	_t5 = mix(_t5, (2.0*_fc_t1__t5*_fc_t1__t5*_fc_t1__t5 - 3.0*_fc_t1__t5*_fc_t1__t5 + 1.0) * 0.03 + (_fc_t1__t5*_fc_t1__t5*_fc_t1__t5 - 2.0*_fc_t1__t5*_fc_t1__t5 + _fc_t1__t5) * 0.0252 + (-2.0*_fc_t1__t5*_fc_t1__t5*_fc_t1__t5 + 3.0*_fc_t1__t5*_fc_t1__t5) * 0.5 + (_fc_t1__t5*_fc_t1__t5*_fc_t1__t5 - _fc_t1__t5*_fc_t1__t5) * 0.585, step(0.5, _t4));
	float _fc_t2__t5 = clamp((_t4 - 0.64) / 0.1, 0.0, 1.0);
	_t5 = mix(_t5, (2.0*_fc_t2__t5*_fc_t2__t5*_fc_t2__t5 - 3.0*_fc_t2__t5*_fc_t2__t5 + 1.0) * 0.5 + (_fc_t2__t5*_fc_t2__t5*_fc_t2__t5 - 2.0*_fc_t2__t5*_fc_t2__t5 + _fc_t2__t5) * 0.4179 + (-2.0*_fc_t2__t5*_fc_t2__t5*_fc_t2__t5 + 3.0*_fc_t2__t5*_fc_t2__t5) * 1.0 + (_fc_t2__t5*_fc_t2__t5*_fc_t2__t5 - _fc_t2__t5*_fc_t2__t5) * 0.0, step(0.64, _t4));
	float _fc_t3__t5 = clamp((_t4 - 0.74) / 0.26, 0.0, 1.0);
	_t5 = mix(_t5, (2.0*_fc_t3__t5*_fc_t3__t5*_fc_t3__t5 - 3.0*_fc_t3__t5*_fc_t3__t5 + 1.0) * 1.0 + (_fc_t3__t5*_fc_t3__t5*_fc_t3__t5 - 2.0*_fc_t3__t5*_fc_t3__t5 + _fc_t3__t5) * 0.0 + (-2.0*_fc_t3__t5*_fc_t3__t5*_fc_t3__t5 + 3.0*_fc_t3__t5*_fc_t3__t5) * 1.0 + (_fc_t3__t5*_fc_t3__t5*_fc_t3__t5 - _fc_t3__t5*_fc_t3__t5) * 0.0, step(0.74, _t4));
	float _cr_t__t6 = clamp(_t5, 0.0, 1.0);
	vec4 _t6 = vec4(0.02, 0.01, 0.01, 1.0);
	_t6 = mix(_t6, vec4(0.3, 0.04, 0.02, 1.0), clamp((_cr_t__t6 - 0.0) / 0.35, 0.0, 1.0));
	_t6 = mix(_t6, vec4(0.95, 0.35, 0.05, 1.0), clamp((_cr_t__t6 - 0.35) / 0.35, 0.0, 1.0));
	_t6 = mix(_t6, vec4(1.0, 0.9, 0.45, 1.0), clamp((_cr_t__t6 - 0.7) / 0.3, 0.0, 1.0));
	float _t7 = _t6.a;
	vec3 _t8 = _t6.rgb;
	float _t9 = _t5 * glow;
	vec3 _t10 = vec3(_t8) * _t9;
	ALBEDO = _t8;
	ROUGHNESS = 0.85;
	EMISSION = _t10;
}
