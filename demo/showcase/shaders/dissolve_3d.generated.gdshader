// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/dissolve_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type spatial;

uniform vec4 base_color: source_color = vec4(0.86, 0.47, 0.36, 1.0);
uniform vec4 edge_color: source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform float edge_width: hint_range(0.0, 0.5, 0.001) = 0.08;
uniform float glow: hint_range(0.0, 20.0, 0.01) = 6.0;
uniform float noise_scale: hint_range(0.0, 10.0, 0.01) = 2.2;
uniform float threshold: hint_range(0.0, 1.0, 0.001) = 0.0;

varying vec3 _v0;

vec3 _sgs_grad_hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

float _sgs_gradient_noise_3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = dot(_sgs_grad_hash3(i), f);
	float n100 = dot(_sgs_grad_hash3(i + vec3(1.0, 0.0, 0.0)), f - vec3(1.0, 0.0, 0.0));
	float n010 = dot(_sgs_grad_hash3(i + vec3(0.0, 1.0, 0.0)), f - vec3(0.0, 1.0, 0.0));
	float n110 = dot(_sgs_grad_hash3(i + vec3(1.0, 1.0, 0.0)), f - vec3(1.0, 1.0, 0.0));
	float n001 = dot(_sgs_grad_hash3(i + vec3(0.0, 0.0, 1.0)), f - vec3(0.0, 0.0, 1.0));
	float n101 = dot(_sgs_grad_hash3(i + vec3(1.0, 0.0, 1.0)), f - vec3(1.0, 0.0, 1.0));
	float n011 = dot(_sgs_grad_hash3(i + vec3(0.0, 1.0, 1.0)), f - vec3(0.0, 1.0, 1.0));
	float n111 = dot(_sgs_grad_hash3(i + vec3(1.0, 1.0, 1.0)), f - vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);
	float n = mix(mix(nx00, nx10, u.y), mix(nx01, nx11, u.y), u.z);
	return clamp(n * 0.866 + 0.5, 0.0, 1.0);
}

float _sgs_fbm_3d(vec3 p, float octaves, float lacunarity, float gain) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int i = 0; i < 8; i++) {
		if (float(i) >= octaves) {
			break;
		}
		sum += amp * _sgs_gradient_noise_3d(p);
		norm += amp;
		p = p * lacunarity + vec3(17.13, 9.71, 4.37);
		amp *= gain;
	}
	return sum / max(norm, 0.00001);
}

void vertex() {
	vec3 _t1 = VERTEX;
	float _t2 = VERTEX.x;
	float _t3 = VERTEX.y;
	float _t4 = VERTEX.z;
	_v0 = _t1;
}

void fragment() {
	vec3 _t0 = base_color.rgb;
	float _t5 = _sgs_fbm_3d(_v0 * noise_scale, 4.0, 2.0, 0.5);
	float _t6 = 0.15 + (threshold - 0.0) / (1.0 - 0.0) * (0.9 - 0.15);
	float _t7 = _t5 - _t6;
	float _t8 = smoothstep(0.0, edge_width, _t7);
	float _t9 = 1.0 - _t8;
	float _t10 = _t9 * glow;
	vec4 _t11 = vec4(edge_color) * _t10;
	vec3 _t12 = _t11.rgb;
	float _t13 = _t7 + 0.5;
	ALBEDO = _t0;
	ROUGHNESS = 0.7;
	EMISSION = _t12;
	ALPHA = _t13;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
