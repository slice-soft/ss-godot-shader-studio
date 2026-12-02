// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/stylized/graphs/toon_watercolor_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type spatial;

uniform float band_softness: hint_range(0.0, 1.0, 0.001) = 0.12;
uniform float bands: hint_range(0.0, 4.0, 0.01) = 2.0;
uniform vec4 base_color: source_color = vec4(0.86, 0.47, 0.36, 1.0);
uniform float grain_scale: hint_range(0.0, 48.0, 0.01) = 24.0;
uniform float granulation: hint_range(0.0, 1.0, 0.001) = 0.35;
uniform vec4 shadow_tint: source_color = vec4(0.42, 0.45, 0.72, 1.0);

float _sgs_toon_band(float value, float steps, float softness) {
	float n = max(floor(steps), 2.0);
	float x = clamp(value, 0.0, 1.0) * n;
	float i = min(floor(x), n - 1.0);
	float w = clamp(softness, 0.0001, 1.0);
	float up = i < n - 1.0 ? smoothstep(1.0 - w, 1.0, x - i) : 0.0;
	return (i + up) / (n - 1.0);
}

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

vec3 _sgs_pigment(vec3 color, float density) {
	return clamp(color - (color - color * color) * (density - 1.0), 0.0, 1.0);
}

void fragment() {
	vec2 _t14 = UV;
	float _t15 = _sgs_fbm(_t14 * grain_scale, 4.0, 2.0, 0.5) * 0.65 + _sgs_gradient_noise(_t14 * grain_scale * 6.0) * 0.35;
	float _t16 = _t15 - 0.5;
	float _t17 = _t16 * granulation;
	float _t18 = 1.0 + _t17;
	vec3 _t19 = _sgs_pigment(base_color.xyz, _t18);
	ALBEDO = _t19;
	ROUGHNESS = 1.0;
}

void light() {
	vec3 _t0 = NORMAL;
	vec3 _t1 = LIGHT;
	float _t2 = ATTENUATION;
	float _t3 = dot(normalize(_t0), normalize(_t1)) * 0.5 + 0.5;
	float _t4 = _t3 * _t2;
	vec3 _t5 = LIGHT_COLOR / PI;
	vec3 _t6 = ALBEDO;
	float _t7 = ROUGHNESS;
	float _t8 = METALLIC;
	vec3 _t9 = BACKLIGHT;
	float _t10 = _sgs_toon_band(_t4, bands, band_softness);
	vec3 _t11 = mix(vec3(shadow_tint.xyz), vec3(vec3(1.0)), _t10);
	vec3 _t12 = vec3(_t11) * vec3(_t5);
	vec3 _t13 = vec3(_t12) * vec3(_t6);
	DIFFUSE_LIGHT += _t13;
}
