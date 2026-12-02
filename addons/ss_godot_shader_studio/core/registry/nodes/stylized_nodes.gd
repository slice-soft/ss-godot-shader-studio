## Painterly / NPR building blocks usable in 2D and 3D: procedural noise, sampler
## sources, texture filters, edge detection, outlines and watercolor helpers.
##
## Every filter takes a `sampler2D` input, so the same node works on a sprite's
## TEXTURE, on the screen texture, on a depth/normal buffer or on any texture
## parameter. Texel sizes come from textureSize(), which keeps the helpers
## independent of the shader domain.
##
## Godot rejects a function that receives samplers with different filter / repeat /
## hint settings across calls in one shader. Helpers therefore never forward their
## sampler to a shared utility (texel size is computed inline), and one filter node
## type should be fed a single kind of sampler per shader.
class_name StylizedNodes

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

const H_GRAD_HASH := \
"""vec2 _sgs_grad_hash(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}"""

const H_GRADIENT_NOISE := \
"""float _sgs_gradient_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = dot(_sgs_grad_hash(i), f);
	float b = dot(_sgs_grad_hash(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(_sgs_grad_hash(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(_sgs_grad_hash(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return clamp(mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.7071 + 0.5, 0.0, 1.0);
}"""

const H_FBM := \
"""float _sgs_fbm(vec2 p, float octaves, float lacunarity, float gain) {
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
}"""

const H_GRAD_HASH_3D := \
"""vec3 _sgs_grad_hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}"""

const H_GRADIENT_NOISE_3D := \
"""float _sgs_gradient_noise_3d(vec3 p) {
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
}"""

const H_FBM_3D := \
"""float _sgs_fbm_3d(vec3 p, float octaves, float lacunarity, float gain) {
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
}"""

## Worley cells in 3D: (distance to the nearest point, gap to the second one, cell id).
const H_VORONOI_3D := \
"""vec3 _sgs_voronoi_3d(vec3 p, float randomness) {
	vec3 n = floor(p);
	vec3 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float cell = 0.0;
	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec3 g = vec3(float(i), float(j), float(k));
				vec3 q = n + g;
				vec3 h = fract(sin(vec3(dot(q, vec3(127.1, 311.7, 74.7)), dot(q, vec3(269.5, 183.3, 246.1)),
						dot(q, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
				vec3 r = g + h * randomness - f;
				float d = dot(r, r);
				if (d < f1) {
					f2 = f1;
					f1 = d;
					cell = fract(sin(dot(q, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
				} else if (d < f2) {
					f2 = d;
				}
			}
		}
	}
	return vec3(sqrt(f1), sqrt(f2) - sqrt(f1), cell);
}"""

## Ridged multifractal: 1 - |2n - 1| squared per octave, each octave weighted by
## the previous one, so ridges stay sharp. Normalised to 0..1.
const H_RIDGED := \
"""float _sgs_ridged(vec2 p, float octaves, float lacunarity, float gain) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	float weight = 1.0;
	for (int i = 0; i < 8; i++) {
		if (float(i) >= octaves) {
			break;
		}
		float n = 1.0 - abs(_sgs_gradient_noise(p) * 2.0 - 1.0);
		n *= n;
		n *= weight;
		weight = clamp(n * 2.0, 0.0, 1.0);
		sum += amp * n;
		norm += amp;
		p = p * lacunarity + vec2(17.13, 9.71);
		amp *= gain;
	}
	return clamp(sum / max(norm, 0.00001), 0.0, 1.0);
}"""

const H_VORONOI := \
"""vec3 _sgs_voronoi(vec2 p, float randomness) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	float cell = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 q = n + g;
			vec2 h = fract(sin(vec2(dot(q, vec2(127.1, 311.7)), dot(q, vec2(269.5, 183.3)))) * 43758.5453);
			vec2 r = g + h * randomness - f;
			float d = dot(r, r);
			if (d < f1) {
				f2 = f1;
				f1 = d;
				cell = fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
			} else if (d < f2) {
				f2 = d;
			}
		}
	}
	return vec3(sqrt(f1), sqrt(f2) - sqrt(f1), cell);
}"""

const H_LUMA := \
"""float _sgs_luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}"""

const H_BLUR := \
"""vec4 _sgs_blur(sampler2D tex, vec2 uv, float radius) {
	vec2 px = radius / vec2(textureSize(tex, 0));
	vec4 c = texture(tex, uv) * 0.2;
	c += (texture(tex, uv + vec2(px.x, 0.0)) + texture(tex, uv - vec2(px.x, 0.0))
		+ texture(tex, uv + vec2(0.0, px.y)) + texture(tex, uv - vec2(0.0, px.y))) * 0.12;
	c += (texture(tex, uv + px) + texture(tex, uv - px)
		+ texture(tex, uv + vec2(px.x, -px.y)) + texture(tex, uv + vec2(-px.x, px.y))) * 0.08;
	return c;
}"""

const H_SOBEL := \
"""float _sgs_sobel(sampler2D tex, vec2 uv, float thickness) {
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
}"""

const H_LINEAR_DEPTH := \
"""float _sgs_linear_depth(sampler2D dtex, vec2 uv, mat4 inv_proj) {
	float d = texture(dtex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}"""

const H_DEPTH_EDGE := \
"""float _sgs_depth_edge(sampler2D dtex, vec2 uv, float thickness, mat4 inv_proj) {
	vec2 px = thickness / vec2(textureSize(dtex, 0));
	float c = _sgs_linear_depth(dtex, uv, inv_proj);
	float l = _sgs_linear_depth(dtex, uv - vec2(px.x, 0.0), inv_proj);
	float r = _sgs_linear_depth(dtex, uv + vec2(px.x, 0.0), inv_proj);
	float t = _sgs_linear_depth(dtex, uv - vec2(0.0, px.y), inv_proj);
	float b = _sgs_linear_depth(dtex, uv + vec2(0.0, px.y), inv_proj);
	return (abs(l + r - 2.0 * c) + abs(t + b - 2.0 * c)) / max(c, 0.0001);
}"""

const H_NORMAL_EDGE := \
"""float _sgs_normal_edge(sampler2D ntex, vec2 uv, float thickness) {
	vec2 px = thickness / vec2(textureSize(ntex, 0));
	vec3 c = texture(ntex, uv).xyz * 2.0 - 1.0;
	float e = 0.0;
	e += 1.0 - dot(c, texture(ntex, uv + vec2(px.x, 0.0)).xyz * 2.0 - 1.0);
	e += 1.0 - dot(c, texture(ntex, uv - vec2(px.x, 0.0)).xyz * 2.0 - 1.0);
	e += 1.0 - dot(c, texture(ntex, uv + vec2(0.0, px.y)).xyz * 2.0 - 1.0);
	e += 1.0 - dot(c, texture(ntex, uv - vec2(0.0, px.y)).xyz * 2.0 - 1.0);
	return e * 0.25;
}"""

const H_SPRITE_OUTLINE := \
"""float _sgs_sprite_outline(sampler2D tex, vec2 uv, float width) {
	vec2 px = width / vec2(textureSize(tex, 0));
	float a = 0.0;
	a = max(a, texture(tex, uv + vec2(px.x, 0.0)).a);
	a = max(a, texture(tex, uv - vec2(px.x, 0.0)).a);
	a = max(a, texture(tex, uv + vec2(0.0, px.y)).a);
	a = max(a, texture(tex, uv - vec2(0.0, px.y)).a);
	a = max(a, texture(tex, uv + px * 0.7071).a);
	a = max(a, texture(tex, uv - px * 0.7071).a);
	a = max(a, texture(tex, uv + vec2(px.x, -px.y) * 0.7071).a);
	a = max(a, texture(tex, uv + vec2(-px.x, px.y) * 0.7071).a);
	return clamp(a - texture(tex, uv).a, 0.0, 1.0);
}"""

const H_KUWAHARA := \
"""float _sgs_kw_region(sampler2D tex, vec2 uv, vec2 dir, vec2 px, int r, out vec3 mean) {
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
}"""

## Bousseau et al. 2006, "Interactive watercolor rendering with temporal coherence
## and abstraction": pigment density d darkens (d > 1) or dilutes (d < 1) a colour
## the way stacked watercolor layers do: C' = C - (C - C^2)(d - 1).
const H_PIGMENT := \
"""vec3 _sgs_pigment(vec3 color, float density) {
	return clamp(color - (color - color * color) * (density - 1.0), 0.0, 1.0);
}"""


# ---------------------------------------------------------------------------
# Registration
# ---------------------------------------------------------------------------

const H_BAYER := \
"""float _sgs_bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}
float _sgs_bayer4(vec2 a) {
	return _sgs_bayer2(a * 0.5) * 0.25 + _sgs_bayer2(a);
}"""

const H_PALETTE4 := \
"""vec3 _sgs_palette4(float v, vec3 c0, vec3 c1, vec3 c2, vec3 c3) {
	float i = floor(clamp(v, 0.0, 1.0) * 3.0 + 0.5);
	return i < 0.5 ? c0 : (i < 1.5 ? c1 : (i < 2.5 ? c2 : c3));
}"""


static func register(r: NodeRegistry) -> void:
	_register_noise(r)
	_register_samplers(r)
	_register_filters(r)
	_register_edges(r)
	_register_watercolor(r)
	_register_outline_3d(r)
	_register_retro(r)


static func _def(id: String, name: String, cat: String,
		keywords: Array, inputs: Array, outputs: Array,
		template: String, stage: int, domain: int,
		helpers: Array[String] = [], auto_uni: Dictionary = {},
		alias: String = "") -> ShaderNodeDefinition:
	var d := ShaderNodeDefinition.new()
	d.id                = id
	d.display_name      = name
	d.category          = cat
	d.keywords          = keywords
	d.inputs            = inputs
	d.outputs           = outputs
	d.compiler_template = template
	d.stage_support     = stage
	d.domain_support    = domain
	d.helper_functions  = helpers
	d.auto_uniform      = auto_uni
	d.alias_expression  = alias
	return d


static func _p(id: String, name: String, type: int,
		default: Variant = null, optional: bool = false) -> Dictionary:
	return {"id": id, "name": name, "type": type, "default": default, "optional": optional}


static func _register_noise(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes

	r.register_definition(_def("noise/gradient", "Gradient Noise", "Noise",
		["gradient noise","perlin","smooth noise","noise 2d"],
		[_p("uv","UV",T.VEC2), _p("scale","Scale",T.FLOAT,4.0)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = _sgs_gradient_noise({uv} * {scale});",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_GRAD_HASH, H_GRADIENT_NOISE]))

	r.register_definition(_def("noise/fbm", "FBM Noise", "Noise",
		["fbm","fractal noise","octaves","clouds","turbulence","fog"],
		[_p("uv","UV",T.VEC2), _p("scale","Scale",T.FLOAT,4.0), _p("octaves","Octaves",T.FLOAT,5.0),
			_p("lacunarity","Lacunarity",T.FLOAT,2.0), _p("gain","Gain",T.FLOAT,0.5)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = _sgs_fbm({uv} * {scale}, {octaves}, {lacunarity}, {gain});",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_GRAD_HASH, H_GRADIENT_NOISE, H_FBM]))

	r.register_definition(_def("noise/gradient_3d", "Gradient Noise 3D", "Noise",
		["gradient noise 3d","perlin 3d","volume noise","world noise"],
		[_p("pos","Position",T.VEC3), _p("scale","Scale",T.FLOAT,1.0)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = _sgs_gradient_noise_3d({pos} * {scale});",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_GRAD_HASH_3D, H_GRADIENT_NOISE_3D]))

	r.register_definition(_def("noise/fbm_3d", "FBM Noise 3D", "Noise",
		["fbm 3d","fractal noise 3d","volumetric","fog density","clouds 3d"],
		[_p("pos","Position",T.VEC3), _p("scale","Scale",T.FLOAT,1.0), _p("octaves","Octaves",T.FLOAT,4.0),
			_p("lacunarity","Lacunarity",T.FLOAT,2.0), _p("gain","Gain",T.FLOAT,0.5)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = _sgs_fbm_3d({pos} * {scale}, {octaves}, {lacunarity}, {gain});",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_GRAD_HASH_3D, H_GRADIENT_NOISE_3D, H_FBM_3D]))

	r.register_definition(_def("noise/voronoi", "Voronoi", "Noise",
		["voronoi","cellular","worley","cells","crackle"],
		[_p("uv","UV",T.VEC2), _p("scale","Scale",T.FLOAT,5.0), _p("randomness","Randomness",T.FLOAT,1.0)],
		[_p("distance","Distance",T.FLOAT), _p("edge","Edge",T.FLOAT), _p("cell","Cell",T.FLOAT)],
		"vec3 _sgs_vor_{distance} = _sgs_voronoi({uv} * {scale}, {randomness});\nfloat {distance} = _sgs_vor_{distance}.x;\nfloat {edge} = _sgs_vor_{distance}.y;\nfloat {cell} = _sgs_vor_{distance}.z;",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_VORONOI]))

	r.register_definition(_def("noise/voronoi_3d", "Voronoi 3D", "Noise",
		["voronoi 3d","worley 3d","cellular 3d","cells 3d","stone","lava cells"],
		[_p("pos","Position",T.VEC3), _p("scale","Scale",T.FLOAT,2.0), _p("randomness","Randomness",T.FLOAT,1.0)],
		[_p("distance","Distance",T.FLOAT), _p("edge","Edge",T.FLOAT), _p("cell","Cell",T.FLOAT)],
		"vec3 _sgs_vor3_{distance} = _sgs_voronoi_3d({pos} * {scale}, {randomness});\nfloat {distance} = _sgs_vor3_{distance}.x;\nfloat {edge} = _sgs_vor3_{distance}.y;\nfloat {cell} = _sgs_vor3_{distance}.z;",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_VORONOI_3D]))

	r.register_definition(_def("noise/ridged", "Ridged FBM", "Noise",
		["ridged","ridged multifractal","mountains","cracks","lightning","veins"],
		[_p("uv","UV",T.VEC2), _p("scale","Scale",T.FLOAT,4.0), _p("octaves","Octaves",T.FLOAT,5.0),
			_p("lacunarity","Lacunarity",T.FLOAT,2.0), _p("gain","Gain",T.FLOAT,0.5)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = _sgs_ridged({uv} * {scale}, {octaves}, {lacunarity}, {gain});",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_GRAD_HASH, H_GRADIENT_NOISE, H_RIDGED]))

	# Domain warp: offset the UVs by two FBM samples (Inigo Quilez's warping), then
	# read FBM at the warped point. strength 0 leaves the UVs untouched.
	r.register_definition(_def("noise/domain_warp", "Domain Warp", "Noise",
		["domain warp","warp","distort","marble","smoke","swirl","flow noise"],
		[_p("uv","UV",T.VEC2), _p("scale","Scale",T.FLOAT,3.0), _p("strength","Strength",T.FLOAT,0.3),
			_p("octaves","Octaves",T.FLOAT,4.0)],
		[_p("uv_out","Warped UV",T.VEC2), _p("noise","Noise",T.FLOAT)],
		"vec2 _sgs_dw_p_{uv_out} = {uv} * {scale};\nvec2 _sgs_dw_q_{uv_out} = vec2(_sgs_fbm(_sgs_dw_p_{uv_out}, {octaves}, 2.0, 0.5), _sgs_fbm(_sgs_dw_p_{uv_out} + vec2(5.2, 1.3), {octaves}, 2.0, 0.5)) * 2.0 - 1.0;\nvec2 {uv_out} = {uv} + _sgs_dw_q_{uv_out} * {strength};\nfloat {noise} = _sgs_fbm({uv_out} * {scale}, {octaves}, 2.0, 0.5);",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_GRAD_HASH, H_GRADIENT_NOISE, H_FBM]))


static func _register_samplers(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes
	var screen_domains := S.DOMAIN_SPATIAL | S.DOMAIN_CANVAS_ITEM | S.DOMAIN_FULLSCREEN

	r.register_definition(_def("sampler/screen", "Screen Sampler", "Samplers",
		["screen sampler","screen texture","backbuffer","post process","grab pass"],
		[], [_p("tex","Screen",T.SAMPLER2D)], "",
		S.STAGE_FRAGMENT, screen_domains, [],
		{"name": "_sgs_screen_sampler", "type": T.SAMPLER2D,
			"glsl_hint": " : hint_screen_texture, filter_linear_mipmap, repeat_disable"},
		"_sgs_screen_sampler"))

	r.register_definition(_def("sampler/depth", "Depth Sampler", "Samplers",
		["depth sampler","depth buffer","depth texture","z buffer"],
		[], [_p("tex","Depth",T.SAMPLER2D)], "",
		S.STAGE_FRAGMENT, S.DOMAIN_SPATIAL, [],
		{"name": "_sgs_depth_sampler", "type": T.SAMPLER2D,
			"glsl_hint": " : hint_depth_texture, filter_nearest, repeat_disable"},
		"_sgs_depth_sampler"))

	r.register_definition(_def("sampler/normal_roughness", "Normal-Roughness Sampler", "Samplers",
		["normal buffer","normal roughness","normals texture","gbuffer"],
		[], [_p("tex","Normal-Roughness",T.SAMPLER2D)], "",
		S.STAGE_FRAGMENT, S.DOMAIN_SPATIAL, [],
		{"name": "_sgs_normal_roughness_sampler", "type": T.SAMPLER2D,
			"glsl_hint": " : hint_normal_roughness_texture, filter_nearest, repeat_disable"},
		"_sgs_normal_roughness_sampler"))

	r.register_definition(_def("sampler/canvas_texture", "Canvas Texture Sampler", "Samplers",
		["texture sampler","sprite sampler","TEXTURE","main texture"],
		[], [_p("tex","Texture",T.SAMPLER2D)], "",
		S.STAGE_VERTEX | S.STAGE_FRAGMENT, S.DOMAIN_CANVAS_ITEM | S.DOMAIN_FULLSCREEN,
		[], {}, "TEXTURE"))

	r.register_definition(_def("screen/linear_depth", "Linear Depth", "Samplers",
		["linear depth","view depth","distance to camera","eye depth"],
		[_p("tex","Depth",T.SAMPLER2D), _p("uv","Screen UV",T.VEC2)],
		[_p("depth","Depth",T.FLOAT)],
		"float {depth} = _sgs_linear_depth({tex}, {uv}, INV_PROJECTION_MATRIX);",
		S.STAGE_FRAGMENT, S.DOMAIN_SPATIAL, [H_LINEAR_DEPTH]))


static func _register_filters(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes

	r.register_definition(_def("filter/blur", "Blur", "Filters",
		["blur","soften","gaussian","bleed","bloom prepass"],
		[_p("tex","Texture",T.SAMPLER2D), _p("uv","UV",T.VEC2), _p("radius","Radius (px)",T.FLOAT,2.0)],
		[_p("rgba","RGBA",T.COLOR), _p("rgb","RGB",T.VEC3)],
		"vec4 {rgba} = _sgs_blur({tex}, {uv}, {radius});\nvec3 {rgb} = {rgba}.rgb;",
		S.STAGE_FRAGMENT, S.DOMAIN_ALL, [H_BLUR]))

	r.register_definition(_def("filter/kuwahara", "Kuwahara", "Filters",
		["kuwahara","painterly","oil paint","watercolor","abstraction"],
		[_p("tex","Texture",T.SAMPLER2D), _p("uv","UV",T.VEC2), _p("radius","Radius (1-4)",T.FLOAT,3.0)],
		[_p("rgba","RGBA",T.COLOR), _p("rgb","RGB",T.VEC3)],
		"vec4 {rgba} = _sgs_kuwahara({tex}, {uv}, {radius});\nvec3 {rgb} = {rgba}.rgb;",
		S.STAGE_FRAGMENT, S.DOMAIN_ALL, [H_KUWAHARA]))


static func _register_edges(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes

	r.register_definition(_def("edge/sobel", "Sobel Edges", "Edge Detection",
		["sobel","edge detection","line art","outline","ink"],
		[_p("tex","Texture",T.SAMPLER2D), _p("uv","UV",T.VEC2), _p("thickness","Thickness (px)",T.FLOAT,1.0)],
		[_p("edge","Edge",T.FLOAT)],
		"float {edge} = _sgs_sobel({tex}, {uv}, {thickness});",
		S.STAGE_FRAGMENT, S.DOMAIN_ALL, [H_LUMA, H_SOBEL]))

	r.register_definition(_def("edge/depth", "Depth Edges", "Edge Detection",
		["depth edges","silhouette","line art 3d","outline post process"],
		[_p("tex","Depth",T.SAMPLER2D), _p("uv","Screen UV",T.VEC2), _p("thickness","Thickness (px)",T.FLOAT,1.0)],
		[_p("edge","Edge",T.FLOAT)],
		"float {edge} = _sgs_depth_edge({tex}, {uv}, {thickness}, INV_PROJECTION_MATRIX);",
		S.STAGE_FRAGMENT, S.DOMAIN_SPATIAL, [H_LINEAR_DEPTH, H_DEPTH_EDGE]))

	r.register_definition(_def("edge/normal", "Normal Edges", "Edge Detection",
		["normal edges","crease","line art 3d","inner lines"],
		[_p("tex","Normal-Roughness",T.SAMPLER2D), _p("uv","Screen UV",T.VEC2), _p("thickness","Thickness (px)",T.FLOAT,1.0)],
		[_p("edge","Edge",T.FLOAT)],
		"float {edge} = _sgs_normal_edge({tex}, {uv}, {thickness});",
		S.STAGE_FRAGMENT, S.DOMAIN_SPATIAL, [H_NORMAL_EDGE]))

	r.register_definition(_def("edge/sprite_outline", "Sprite Outline", "Edge Detection",
		["sprite outline","2d outline","alpha outline","stroke","border"],
		[_p("tex","Texture",T.SAMPLER2D), _p("uv","UV",T.VEC2), _p("width","Width (px)",T.FLOAT,2.0)],
		[_p("mask","Mask",T.FLOAT)],
		"float {mask} = _sgs_sprite_outline({tex}, {uv}, {width});",
		S.STAGE_FRAGMENT, S.DOMAIN_ALL, [H_SPRITE_OUTLINE]))


static func _register_watercolor(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes

	r.register_definition(_def("stylize/uv_wobble", "UV Wobble", "Stylized",
		["wobble","distort","hand drawn","wiggle","watercolor","boil"],
		[_p("uv","UV",T.VEC2), _p("scale","Scale",T.FLOAT,8.0), _p("strength","Strength",T.FLOAT,0.01),
			_p("time","Time",T.FLOAT,0.0)],
		[_p("uv_out","UV",T.VEC2)],
		"vec2 {uv_out} = {uv} + (vec2(_sgs_gradient_noise({uv} * {scale} + vec2({time})), _sgs_gradient_noise({uv} * {scale} + vec2(5.2, 1.3) - vec2({time}))) - 0.5) * {strength};",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_GRAD_HASH, H_GRADIENT_NOISE]))

	r.register_definition(_def("stylize/paper_grain", "Paper Grain", "Stylized",
		["paper","grain","canvas texture","paper texture","watercolor paper"],
		[_p("uv","UV",T.VEC2), _p("scale","Scale",T.FLOAT,40.0)],
		[_p("grain","Grain",T.FLOAT)],
		"float {grain} = _sgs_fbm({uv} * {scale}, 4.0, 2.0, 0.5) * 0.65 + _sgs_gradient_noise({uv} * {scale} * 6.0) * 0.35;",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_GRAD_HASH, H_GRADIENT_NOISE, H_FBM]))

	r.register_definition(_def("stylize/pigment_density", "Pigment Density", "Stylized",
		["pigment","watercolor","density","edge darkening","granulation","wash"],
		[_p("color","Color",T.VEC3), _p("density","Density",T.FLOAT,1.0)],
		[_p("result","Result",T.VEC3)],
		"vec3 {result} = _sgs_pigment({color}, {density});",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_PIGMENT]))

	r.register_definition(_def("stylize/watercolor", "Watercolor Pigment", "Stylized",
		["watercolor","edge darkening","granulation","pigment pooling","wet edges"],
		[_p("color","Color",T.VEC3), _p("edge","Edge",T.FLOAT,0.0), _p("grain","Grain",T.FLOAT,0.5),
			_p("edge_darkening","Edge Darkening",T.FLOAT,1.5), _p("granulation","Granulation",T.FLOAT,0.6)],
		[_p("result","Result",T.VEC3)],
		"vec3 {result} = _sgs_pigment({color}, 1.0 + {edge_darkening} * clamp({edge}, 0.0, 1.0) + {granulation} * ({grain} - 0.5));",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_PIGMENT]))


static func _register_outline_3d(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes

	r.register_definition(_def("outline/hull_offset", "Inverted Hull Offset", "Stylized",
		["inverted hull","outline","shell","toon outline","silhouette"],
		[_p("width","Width",T.FLOAT,0.02), _p("screen_constant","Screen Constant",T.FLOAT,0.0)],
		[_p("offset","Offset",T.VEC3)],
		"float _sgs_hull_d_{offset} = max(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z, 0.0001);\nvec3 {offset} = normalize(NORMAL) * {width} * mix(1.0, _sgs_hull_d_{offset}, clamp({screen_constant}, 0.0, 1.0));",
		S.STAGE_VERTEX, S.DOMAIN_SPATIAL))

	r.register_definition(_def("postprocess/fullscreen_quad", "Fullscreen Quad Position", "Stylized",
		["fullscreen quad","post process 3d","clip position","screen quad"],
		[], [_p("position","Clip Position",T.VEC4)],
		"vec4 {position} = vec4(VERTEX.xy, 1.0, 1.0);",
		S.STAGE_VERTEX, S.DOMAIN_SPATIAL))

	r.register_definition(_def("output/clip_position", "Clip Position Output", "Output",
		["position","clip position","POSITION","fullscreen quad","post process 3d"],
		[_p("position","Position",T.VEC4,null,true)], [],
		"POSITION = {position};",
		S.STAGE_VERTEX, S.DOMAIN_SPATIAL))


## Retro / low-res building blocks: pixel grids, ordered dithering, fixed palettes.
static func _register_retro(r: NodeRegistry) -> void:
	var T := SGSTypes.ShaderType
	var S := SGSTypes

	r.register_definition(_def("uv/pixelate", "Pixelate", "UV",
		["pixelate","low res","pixel grid","retro","game boy","snap uv","mosaic"],
		[_p("uv","UV",T.VEC2), _p("width","Width (px)",T.FLOAT,160.0), _p("height","Height (px)",T.FLOAT,144.0)],
		[_p("uv_out","Pixel UV",T.VEC2), _p("pixel","Pixel Coord",T.VEC2), _p("cell","Cell UV",T.VEC2)],
		"vec2 _sgs_px_res_{uv_out} = max(vec2({width}, {height}), vec2(1.0));\nvec2 _sgs_px_{uv_out} = {uv} * _sgs_px_res_{uv_out};\nvec2 {pixel} = floor(_sgs_px_{uv_out});\nvec2 {cell} = fract(_sgs_px_{uv_out});\nvec2 {uv_out} = ({pixel} + 0.5) / _sgs_px_res_{uv_out};",
		S.STAGE_ANY, S.DOMAIN_ALL))

	r.register_definition(_def("effects/bayer_dither", "Bayer Dither", "Effects",
		["bayer","ordered dither","dither","retro","game boy","pixel art","banding"],
		[_p("pixel","Pixel Coord",T.VEC2), _p("value","Value",T.FLOAT,0.5), _p("spread","Spread",T.FLOAT,0.33)],
		[_p("result","Result",T.FLOAT)],
		"float {result} = {value} + (_sgs_bayer4({pixel}) - 0.5) * {spread};",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_BAYER]))

	r.register_definition(_def("image/palette_4", "Palette (4 colours)", "Image Effects",
		["palette","4 colors","game boy","retro","quantize","color ramp","gradient map"],
		[_p("value","Value",T.FLOAT,0.5),
			_p("c0","Darkest",T.COLOR), _p("c1","Dark",T.COLOR),
			_p("c2","Light",T.COLOR), _p("c3","Lightest",T.COLOR)],
		[_p("rgb","RGB",T.VEC3)],
		"vec3 {rgb} = _sgs_palette4({value}, vec4({c0}).rgb, vec4({c1}).rgb, vec4({c2}).rgb, vec4({c3}).rgb);",
		S.STAGE_ANY, S.DOMAIN_ALL, [H_PALETTE4]))

	r.register_definition(_def("effects/pixel_grid", "Pixel Grid", "Effects",
		["lcd","pixel grid","screen door","scanlines","grid","retro"],
		[_p("cell","Cell UV",T.VEC2), _p("width","Line Width",T.FLOAT,0.12)],
		[_p("mask","Grid Mask",T.FLOAT)],
		"vec2 _sgs_pg_{mask} = step(vec2(1.0 - {width}), {cell});\nfloat {mask} = max(_sgs_pg_{mask}.x, _sgs_pg_{mask}.y);",
		S.STAGE_ANY, S.DOMAIN_ALL))
