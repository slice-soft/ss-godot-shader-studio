## Color Ramp and Float Curve nodes: property parsing, CPU sampling and the GLSL
## they compile to. tools/verify_node_catalog.gd also runs both nodes through
## Godot's shader parser with their default properties.
extends TestCase

var compiler: ShaderGraphCompiler


func setup() -> void:
	compiler = ShaderGraphCompiler.new()


func _compile(def_id: String, out_port: String, props: Dictionary) -> String:
	var doc := ShaderGraphDocument.new()
	doc.set_shader_domain("canvas_item")
	var n := doc.add_node(def_id, Vector2.ZERO)
	for k in props:
		doc.get_node(n).set_property(k, props[k])
	var out := doc.add_node("output/canvas_item", Vector2(300, 0))
	if out_port == "result":
		var c := doc.add_node("color/vec3_to_color", Vector2(150, 0))
		doc.add_edge(n, "result", c, "rgb")
		doc.add_edge(c, "color", out, "color")
	else:
		doc.add_edge(n, out_port, out, "color")
	var result := compiler.compile_gd(doc)
	assert_true(result["success"], str(result["issues"]))
	return result["shader_code"]


func test_stops_parse_sort_and_round_trip() -> void:
	var stops := RampCurve.parse_stops("1.0,1,0,0,1;0.0,0,0,1,1;0.5,0,1,0")
	assert_eq(stops.size(), 3)
	assert_eq(stops[0]["pos"], 0.0, "sorted by position")
	assert_eq(stops[1]["color"], Color(0, 1, 0, 1), "alpha defaults to 1")
	assert_eq(RampCurve.stops_to_string(stops), "0.0,0.0,0.0,1.0,1.0;0.5,0.0,1.0,0.0,1.0;1.0,1.0,0.0,0.0,1.0")


func test_bad_data_falls_back_to_defaults() -> void:
	assert_eq(RampCurve.parse_stops("garbage").size(), 2)
	assert_eq(RampCurve.parse_stops(null)[1]["color"], Color.WHITE)
	assert_eq(RampCurve.parse_points("x,y;;"), [Vector2(0, 0), Vector2(1, 1)])


func test_ramp_sampling_modes() -> void:
	var stops := RampCurve.parse_stops("0.2,0,0,0,1;0.8,1,1,1,1")
	assert_eq(RampCurve.sample_ramp(stops, "linear", 0.0), Color.BLACK, "before first stop")
	assert_eq(RampCurve.sample_ramp(stops, "linear", 1.0), Color.WHITE, "after last stop")
	assert_true(is_equal_approx(RampCurve.sample_ramp(stops, "linear", 0.5).r, 0.5))
	assert_true(RampCurve.sample_ramp(stops, "ease", 0.35).r < 0.25, "ease starts slower")
	assert_eq(RampCurve.sample_ramp(stops, "constant", 0.79), Color.BLACK)
	assert_eq(RampCurve.sample_ramp(stops, "constant", 0.8), Color.WHITE)


func test_curve_sampling_is_monotone_and_hits_points() -> void:
	var pts := RampCurve.parse_points("0,0;0.3,0.9;0.6,1;1,1")
	for p in pts:
		assert_true(is_equal_approx(RampCurve.sample_curve(pts, "smooth", p.x), p.y), "passes through %s" % p)
	var prev := -1.0
	for i in 101:
		var y := RampCurve.sample_curve(pts, "smooth", i / 100.0)
		assert_true(y >= prev - 1e-5 and y <= 1.0 + 1e-5, "monotone, no overshoot at %d" % i)
		prev = y
	assert_true(is_equal_approx(RampCurve.sample_curve(pts, "linear", 0.15), 0.45))


func test_color_ramp_compiles_its_stops() -> void:
	var code := _compile("color/color_ramp", "color",
			{"stops": "0.0,1,0,0,1;0.5,0,1,0,1;1.0,0,0,1,1", "interpolation": "linear"})
	assert_contains(code, "vec4(1.0, 0.0, 0.0, 1.0)")
	assert_contains(code, "vec4(0.0, 1.0, 0.0, 1.0)")
	assert_contains(code, "vec4(0.0, 0.0, 1.0, 1.0)")
	assert_contains(code, "clamp(0.5, 0.0, 1.0)", "fac default feeds the ramp")


func test_color_ramp_modes_emit_different_weights() -> void:
	var stops := "0.0,0,0,0,1;1.0,1,1,1,1"
	assert_contains(_compile("color/color_ramp", "color", {"stops": stops, "interpolation": "constant"}), "step(1.0, ")
	assert_contains(_compile("color/color_ramp", "color", {"stops": stops, "interpolation": "ease"}), "smoothstep(0.0, 1.0, ")


func test_float_curve_compiles_segments() -> void:
	var smooth := _compile("math/float_curve", "result", {"points": "0,0;0.5,1;1,0", "mode": "smooth"})
	assert_contains(smooth, "_fc_t0_")
	assert_contains(smooth, "_fc_t1_")
	var linear := _compile("math/float_curve", "result", {"points": "0,0;1,1", "mode": "linear"})
	assert_contains(linear, "mix(0.0, 1.0, ")


func test_new_nodes_declare_default_properties() -> void:
	var reg := Engine.get_singleton("NodeRegistry") as NodeRegistry
	assert_eq(reg.get_definition("color/color_ramp").properties_schema["stops"], RampCurve.DEFAULT_STOPS)
	assert_eq(reg.get_definition("math/float_curve").properties_schema["mode"], "smooth")
