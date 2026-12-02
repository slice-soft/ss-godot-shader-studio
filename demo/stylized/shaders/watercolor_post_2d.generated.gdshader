// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/stylized/graphs/watercolor_post_2d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type canvas_item;

uniform sampler2D _sgs_screen_sampler : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float boil_fps: hint_range(0.0, 8.0, 0.01) = 4.0;
uniform float edge_darkening: hint_range(0.0, 4.0, 0.01) = 1.6;
uniform float granulation: hint_range(0.0, 2.0, 0.01) = 0.6;
uniform float paint_radius: hint_range(0.0, 6.0, 0.01) = 3.0;
uniform vec4 paper_tint: source_color = vec4(0.97, 0.94, 0.86, 1.0);
uniform float wobble_strength: hint_range(0.0, 1.0, 0.001) = 0.006;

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

float _sgs_kw_region(sampler2D tex, vec2 uv, vec2 dir, vec2 px, int r, out vec3 mean) {
	vec3 sum = vec3(0.0);
	vec3 sq = vec3(0.0);
	float n = 0.0;
	for (int j = 0; j <= 4; j++) {
		if (j > r) {
			break;
		}
		for (int i = 0; i <= 4; i++) {
			if (i > r) {
				break;
			}
			vec3 c = texture(tex, uv + vec2(float(i), float(j)) * dir * px).rgb;
			sum += c;
			sq += c * c;
			n += 1.0;
		}
	}
	mean = sum / n;
	vec3 v = sq / n - mean * mean;
	return v.r + v.g + v.b;
}

vec4 _sgs_kuwahara(sampler2D tex, vec2 uv, float radius) {
	vec2 px = 1.0 / vec2(textureSize(tex, 0));
	int r = int(clamp(radius, 1.0, 4.0));
	vec3 m0;
	vec3 m1;
	vec3 m2;
	vec3 m3;
	float v0 = _sgs_kw_region(tex, uv, vec2(-1.0, -1.0), px, r, m0);
	float v1 = _sgs_kw_region(tex, uv, vec2(1.0, -1.0), px, r, m1);
	float v2 = _sgs_kw_region(tex, uv, vec2(-1.0, 1.0), px, r, m2);
	float v3 = _sgs_kw_region(tex, uv, vec2(1.0, 1.0), px, r, m3);
	vec3 best = m0;
	float bv = v0;
	if (v1 < bv) { bv = v1; best = m1; }
	if (v2 < bv) { bv = v2; best = m2; }
	if (v3 < bv) { bv = v3; best = m3; }
	return vec4(best, texture(tex, uv).a);
}

float _sgs_luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float _sgs_sobel(sampler2D tex, vec2 uv, float thickness) {
	vec2 px = thickness / vec2(textureSize(tex, 0));
	float tl = _sgs_luma(texture(tex, uv + px * vec2(-1.0, -1.0)).rgb);
	float tc = _sgs_luma(texture(tex, uv + px * vec2(0.0, -1.0)).rgb);
	float tr = _sgs_luma(texture(tex, uv + px * vec2(1.0, -1.0)).rgb);
	float ml = _sgs_luma(texture(tex, uv + px * vec2(-1.0, 0.0)).rgb);
	float mr = _sgs_luma(texture(tex, uv + px * vec2(1.0, 0.0)).rgb);
	float bl = _sgs_luma(texture(tex, uv + px * vec2(-1.0, 1.0)).rgb);
	float bc = _sgs_luma(texture(tex, uv + px * vec2(0.0, 1.0)).rgb);
	float br = _sgs_luma(texture(tex, uv + px * vec2(1.0, 1.0)).rgb);
	float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
	float gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br;
	return sqrt(gx * gx + gy * gy);
}

vec3 _sgs_pigment(vec3 color, float density) {
	return clamp(color - (color - color * color) * (density - 1.0), 0.0, 1.0);
}

void fragment() {
	vec2 _t0 = SCREEN_UV;
	float _t1 = _sgs_fbm(_t0 * 36.0, 4.0, 2.0, 0.5) * 0.65 + _sgs_gradient_noise(_t0 * 36.0 * 6.0) * 0.35;
	vec3 _t2 = mix(vec3(paper_tint.xyz), vec3(vec3(1.0)), _t1);
	float _t3 = TIME;
	float _t4 = _t3 * boil_fps;
	float _t5 = floor(_t4);
	vec2 _t6 = _t0 + (vec2(_sgs_gradient_noise(_t0 * 12.0 + vec2(_t5)), _sgs_gradient_noise(_t0 * 12.0 + vec2(5.2, 1.3) - vec2(_t5))) - 0.5) * wobble_strength;
	vec4 _t7 = _sgs_kuwahara(_sgs_screen_sampler, _t6, paint_radius);
	vec3 _t8 = _t7.rgb;
	float _t9 = _sgs_sobel(_sgs_screen_sampler, _t6, 2.0);
	vec3 _t10 = _sgs_pigment(_t8, 1.0 + edge_darkening * clamp(_t9, 0.0, 1.0) + granulation * (_t1 - 0.5));
	vec3 _t11 = vec3(_t10) * vec3(_t2);
	COLOR = vec4(_t11, 1.0);
}
