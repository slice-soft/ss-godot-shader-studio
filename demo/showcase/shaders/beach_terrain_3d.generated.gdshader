// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/beach_terrain_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type spatial;

uniform float blend: hint_range(0.0, 2.0, 0.001) = 0.2;
uniform float edge_noise: hint_range(0.0, 4.0, 0.01) = 0.8;
uniform vec4 grass: source_color = vec4(0.36, 0.58, 0.28, 1.0);
uniform float noise_scale: hint_range(0.0, 4.0, 0.01) = 0.6;
uniform vec4 rock: source_color = vec4(0.55, 0.53, 0.52, 1.0);
uniform float rock_height: hint_range(0.0, 20.0, 0.01) = 4.6;
uniform vec4 sand: source_color = vec4(0.93, 0.84, 0.62, 1.0);
uniform float sand_top: hint_range(-2.0, 10.0, 0.01) = 1.1;
uniform float water_level: hint_range(-5.0, 5.0, 0.01) = 0.0;
uniform vec4 wet_sand: source_color = vec4(0.62, 0.52, 0.38, 1.0);
uniform float wet_width: hint_range(0.0, 2.0, 0.001) = 0.35;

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

void vertex() {
	vec3 _t0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	_v0 = _t0;
}

void fragment() {
	float _t1 = _v0.x;
	float _t2 = _v0.y;
	float _t3 = _v0.z;
	vec2 _t4 = vec2(_t1, _t3);
	float _t5 = _sgs_fbm(_t4 * noise_scale, 4.0, 2.0, 0.5);
	float _t6 = _t5 - 0.5;
	float _t7 = _t6 * edge_noise;
	float _t8 = _t2 + _t7;
	float _t9 = _sgs_fbm(_t4 * 2.5, 4.0, 2.0, 0.5) * 0.65 + _sgs_gradient_noise(_t4 * 2.5 * 6.0) * 0.35;
	float _t10 = _t9 * 0.3 + 0.85;
	float _t11 = water_level + wet_width;
	float _t12 = smoothstep(water_level, _t11, _t8);
	float _t13 = mix(0.35, 0.95, _t12);
	float _t14 = sand_top - blend;
	float _t15 = sand_top + blend;
	float _t16 = smoothstep(_t14, _t15, _t8);
	float _t17 = rock_height - blend;
	float _t18 = rock_height + blend;
	float _t19 = smoothstep(_t17, _t18, _t8);
	vec4 _t20 = mix(vec4(sand), vec4(grass), _t16);
	vec4 _t21 = mix(vec4(_t20), vec4(rock), _t19);
	vec4 _t22 = mix(vec4(wet_sand), vec4(_t21), _t12);
	vec4 _t23 = vec4(_t22) * _t10;
	vec3 _t24 = _t23.rgb;
	ALBEDO = _t24;
	ROUGHNESS = _t13;
}
