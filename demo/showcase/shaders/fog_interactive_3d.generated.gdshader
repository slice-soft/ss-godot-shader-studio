// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/fog_interactive_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type fog;

uniform vec3 clear_center = vec3(0.0, -1000.0, 0.0);
uniform float clear_falloff: hint_range(0.01, 10.0, 0.01) = 2.0;
uniform float clear_radius: hint_range(0.0, 20.0, 0.01) = 2.5;
uniform float density: hint_range(0.0, 10.0, 0.01) = 1.4;
uniform vec3 drift = vec3(0.6, 0.05, 0.25);
uniform float edge_fade: hint_range(0.01, 10.0, 0.01) = 2.0;
uniform vec4 fog_color: source_color = vec4(0.86, 0.89, 0.95, 1.0);
uniform float glow: hint_range(0.0, 2.0, 0.001) = 0.25;
uniform float noise_scale: hint_range(0.0, 2.0, 0.001) = 0.25;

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

void fog() {
	vec3 _t0 = WORLD_POSITION;
	float _t1 = TIME;
	float _t2 = SDF;
	float _t3 = -(_t2);
	vec3 _t4 = fog_color.rgb;
	vec3 _t5 = vec3(_t4) * glow;
	float _t6 = _t3 / edge_fade;
	float _t7 = clamp(_t6, 0.0, 1.0);
	vec3 _t8 = vec3(drift) * _t1;
	vec3 _t9 = vec3(_t0) + vec3(_t8);
	float _t10 = _sgs_fbm_3d(_t9 * noise_scale, 4.0, 2.0, 0.5);
	float _t11 = smoothstep(0.3, 0.7, _t10);
	float _t12 = _t11 * _t7;
	float _t13 = distance(_t0, clear_center);
	float _t14 = clear_radius + clear_falloff;
	float _t15 = smoothstep(clear_radius, _t14, _t13);
	float _t16 = _t12 * _t15;
	float _t17 = _t16 * density;
	ALBEDO = _t4;
	DENSITY = _t17;
	EMISSION = _t5;
}
