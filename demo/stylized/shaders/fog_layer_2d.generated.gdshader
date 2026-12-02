// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/stylized/graphs/fog_layer_2d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type canvas_item;

uniform float density: hint_range(0.0, 2.0, 0.01) = 0.85;
uniform float fade_height: hint_range(0.0, 2.0, 0.01) = 0.75;
uniform vec4 fog_color: source_color = vec4(0.92, 0.93, 0.96, 1.0);
uniform float noise_scale: hint_range(0.0, 6.0, 0.01) = 3.0;
uniform vec2 speed = vec2(0.015, 0.0);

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
	vec3 _t0 = fog_color.rgb;
	vec2 _t1 = UV;
	float _t2 = _t1.x;
	float _t3 = _t1.y;
	float _t4 = smoothstep(0.0, fade_height, _t3);
	float _t5 = TIME;
	vec2 _t6 = _t1 + speed * _t5;
	float _t7 = _sgs_fbm(_t6 * noise_scale, 5.0, 2.0, 0.5);
	float _t8 = smoothstep(0.35, 0.75, _t7);
	float _t9 = _t8 * _t4;
	float _t10 = _t9 * density;
	vec4 _t11 = vec4(_t0, _t10);
	COLOR = _t11;
}
