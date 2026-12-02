// ============================================================
// GENERATED FILE — DO NOT EDIT MANUALLY
// Source: res://demo/stylized/graphs/inverted_hull_outline_3d.gshadergraph
// Compiled by: Godot Shader Studio 0.3.0-gdscript
// ============================================================
shader_type spatial;

render_mode cull_front, unshaded, shadows_disabled;

uniform vec4 outline_color: source_color = vec4(0.16, 0.12, 0.14, 1.0);
uniform float outline_width: hint_range(0.0, 1.0, 0.001) = 0.004;
uniform float screen_constant: hint_range(0.0, 2.0, 0.01) = 1.0;

void vertex() {
	float _sgs_hull_d__t0 = max(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z, 0.0001);
	vec3 _t0 = normalize(NORMAL) * outline_width * mix(1.0, _sgs_hull_d__t0, clamp(screen_constant, 0.0, 1.0));
	VERTEX += _t0;
}

void fragment() {
	ALBEDO = outline_color.xyz;
}
