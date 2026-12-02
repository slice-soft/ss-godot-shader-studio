// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/showcase/graphs/dissolve_sprite_2d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type canvas_item;

uniform vec4 edge_color: source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float edge_width: hint_range(0.0, 0.5, 0.001) = 0.08;
uniform float noise_scale: hint_range(0.0, 20.0, 0.01) = 5.0;
uniform float threshold: hint_range(0.0, 1.0, 0.001) = 0.0;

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
	vec4 _t0 = texture(TEXTURE, UV);
	vec3 _t1 = _t0.rgb;
	float _t2 = _t0.r;
	float _t3 = _t0.g;
	float _t4 = _t0.b;
	float _t5 = _t0.a;
	vec2 _t6 = UV;
	float _t7 = _sgs_fbm(_t6 * noise_scale, 5.0, 2.0, 0.5);
	float _t8 = 0.15 + (threshold - 0.0) / (1.0 - 0.0) * (0.9 - 0.15);
	float _t9 = _t7 - _t8;
	float _t10 = step(0.0, _t9);
	float _t11 = smoothstep(0.0, edge_width, _t9);
	float _t12 = 1.0 - _t11;
	vec4 _t13 = mix(vec4(_t0), vec4(edge_color), _t12);
	vec3 _t14 = _t13.rgb;
	float _t15 = _t5 * _t10;
	vec4 _t16 = vec4(_t14, _t15);
	COLOR = _t16;
}
