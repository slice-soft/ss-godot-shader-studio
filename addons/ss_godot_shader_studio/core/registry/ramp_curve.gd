## Color Ramp and Float Curve: property formats, CPU sampling (for the editor
## widgets) and the GLSL each node compiles to. Both nodes keep their data in
## plain string properties so graphs stay readable JSON:
##
##   stops:  "pos,r,g,b,a;pos,r,g,b,a"   pos in 0..1, colour components in 0..1
##   points: "x,y;x,y"                   x in 0..1, y in 0..1
##
## The GLSL is a chain of mix() calls over the sorted stops/points, so the
## generated code needs no arrays or loops and works in every stage.
class_name RampCurve

const DEFAULT_STOPS := "0.0,0.0,0.0,0.0,1.0;1.0,1.0,1.0,1.0,1.0"
const DEFAULT_POINTS := "0.0,0.0;1.0,1.0"
const RAMP_MODES := ["linear", "ease", "constant"]
const CURVE_MODES := ["smooth", "linear"]


# ---------------------------------------------------------------------------
# Parsing
# ---------------------------------------------------------------------------

## [{pos: float, color: Color}] sorted by pos. Malformed entries are skipped;
## an empty result falls back to the default black → white ramp.
static func parse_stops(text: Variant) -> Array:
	var stops: Array = []
	for part in str(text if text != null else "").split(";", false):
		var v := part.split(",", false)
		if v.size() < 4 or not _all_floats(v):
			continue
		var a := float(v[4]) if v.size() > 4 else 1.0
		stops.append({"pos": clampf(float(v[0]), 0.0, 1.0),
				"color": Color(float(v[1]), float(v[2]), float(v[3]), a)})
	if stops.is_empty():
		return parse_stops(DEFAULT_STOPS)
	stops.sort_custom(func(a, b): return a["pos"] < b["pos"])
	return stops


static func stops_to_string(stops: Array) -> String:
	var parts := PackedStringArray()
	for s in stops:
		var c: Color = s["color"]
		parts.append("%s,%s,%s,%s,%s" % [_num(s["pos"]), _num(c.r), _num(c.g), _num(c.b), _num(c.a)])
	return ";".join(parts)


## [Vector2] sorted by x. Falls back to the identity line when empty.
static func parse_points(text: Variant) -> Array:
	var points: Array = []
	for part in str(text if text != null else "").split(";", false):
		var v := part.split(",", false)
		if v.size() < 2 or not _all_floats(v):
			continue
		points.append(Vector2(clampf(float(v[0]), 0.0, 1.0), float(v[1])))
	if points.is_empty():
		return parse_points(DEFAULT_POINTS)
	points.sort_custom(func(a, b): return a.x < b.x)
	return points


static func points_to_string(points: Array) -> String:
	var parts := PackedStringArray()
	for p in points:
		parts.append("%s,%s" % [_num(p.x), _num(p.y)])
	return ";".join(parts)


static func ramp_mode(props: Dictionary) -> String:
	var m := str(props.get("interpolation", "linear"))
	return m if RAMP_MODES.has(m) else "linear"


static func curve_mode(props: Dictionary) -> String:
	var m := str(props.get("mode", "smooth"))
	return m if CURVE_MODES.has(m) else "smooth"


# ---------------------------------------------------------------------------
# CPU sampling — mirrors the GLSL below exactly
# ---------------------------------------------------------------------------

static func sample_ramp(stops: Array, mode: String, t: float) -> Color:
	t = clampf(t, 0.0, 1.0)
	var c: Color = stops[0]["color"]
	for i in range(1, stops.size()):
		c = c.lerp(stops[i]["color"], _ramp_weight(stops[i - 1]["pos"], stops[i]["pos"], mode, t))
	return c


static func sample_curve(points: Array, mode: String, x: float) -> float:
	var r: float = points[0].y
	var m := tangents(points) if mode == "smooth" else []
	for i in points.size() - 1:
		if x < points[i].x:
			continue
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var dx := maxf(b.x - a.x, 1e-5)
		var t := clampf((x - a.x) / dx, 0.0, 1.0)
		if mode == "smooth":
			r = _hermite(a.y, b.y, m[i] * dx, m[i + 1] * dx, t)
		else:
			r = lerpf(a.y, b.y, t)
	return r


static func _ramp_weight(p0: float, p1: float, mode: String, t: float) -> float:
	if mode == "constant":
		return 1.0 if t >= p1 else 0.0
	var w := clampf((t - p0) / maxf(p1 - p0, 1e-5), 0.0, 1.0)
	return w * w * (3.0 - 2.0 * w) if mode == "ease" else w


static func _hermite(y0: float, y1: float, m0: float, m1: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * y0 + (t3 - 2.0 * t2 + t) * m0 \
			+ (-2.0 * t3 + 3.0 * t2) * y1 + (t3 - t2) * m1


## Monotone cubic (Fritsch–Carlson) slopes: the smooth curve never overshoots
## between two points, so a curve kept inside 0..1 stays inside 0..1.
static func tangents(points: Array) -> Array:
	var n := points.size()
	var m: Array = []
	m.resize(n)
	m.fill(0.0)
	if n < 2:
		return m
	var d: Array = []
	for i in n - 1:
		d.append((points[i + 1].y - points[i].y) / maxf(points[i + 1].x - points[i].x, 1e-5))
	m[0] = d[0]
	m[n - 1] = d[n - 2]
	for i in range(1, n - 1):
		m[i] = 0.0 if d[i - 1] * d[i] <= 0.0 else (d[i - 1] + d[i]) * 0.5
	for i in n - 1:
		if is_zero_approx(d[i]):
			m[i] = 0.0
			m[i + 1] = 0.0
			continue
		var a: float = m[i] / d[i]
		var b: float = m[i + 1] / d[i]
		var h := a * a + b * b
		if h > 9.0:
			var tau := 3.0 / sqrt(h)
			m[i] = tau * a * d[i]
			m[i + 1] = tau * b * d[i]
	return m


# ---------------------------------------------------------------------------
# GLSL templates ({fac}/{color}/{alpha} and {x}/{result} are port placeholders)
# ---------------------------------------------------------------------------

static func ramp_template(props: Dictionary) -> String:
	var stops := parse_stops(props.get("stops", DEFAULT_STOPS))
	var mode := ramp_mode(props)
	var lines := PackedStringArray()
	lines.append("float _cr_t_{color} = clamp({fac}, 0.0, 1.0);")
	lines.append("vec4 {color} = %s;" % _vec4(stops[0]["color"]))
	for i in range(1, stops.size()):
		var p0: float = stops[i - 1]["pos"]
		var p1: float = stops[i]["pos"]
		var w: String
		if mode == "constant":
			w = "step(%s, _cr_t_{color})" % _num(p1)
		else:
			w = "clamp((_cr_t_{color} - %s) / %s, 0.0, 1.0)" % [_num(p0), _num(maxf(p1 - p0, 1e-5))]
			if mode == "ease":
				w = "smoothstep(0.0, 1.0, %s)" % w
		lines.append("{color} = mix({color}, %s, %s);" % [_vec4(stops[i]["color"]), w])
	lines.append("float {alpha} = {color}.a;")
	return "\n".join(lines)


static func curve_template(props: Dictionary) -> String:
	var points := parse_points(props.get("points", DEFAULT_POINTS))
	var mode := curve_mode(props)
	var lines := PackedStringArray()
	lines.append("float {result} = %s;" % _num(points[0].y))
	var m := tangents(points)
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var dx := maxf(b.x - a.x, 1e-5)
		var t := "_fc_t%d_{result}" % i
		lines.append("float %s = clamp(({x} - %s) / %s, 0.0, 1.0);" % [t, _num(a.x), _num(dx)])
		var seg: String
		if mode == "smooth":
			seg = ("(2.0*%s*%s*%s - 3.0*%s*%s + 1.0) * %s + (%s*%s*%s - 2.0*%s*%s + %s) * %s"
					+ " + (-2.0*%s*%s*%s + 3.0*%s*%s) * %s + (%s*%s*%s - %s*%s) * %s") % [
				t, t, t, t, t, _num(a.y), t, t, t, t, t, t, _num(m[i] * dx),
				t, t, t, t, t, _num(b.y), t, t, t, t, t, _num(m[i + 1] * dx)]
		else:
			seg = "mix(%s, %s, %s)" % [_num(a.y), _num(b.y), t]
		lines.append("{result} = mix({result}, %s, step(%s, {x}));" % [seg, _num(a.x)])
	return "\n".join(lines)


# ---------------------------------------------------------------------------

static func _vec4(c: Color) -> String:
	return "vec4(%s, %s, %s, %s)" % [_num(c.r), _num(c.g), _num(c.b), _num(c.a)]


## GLSL float literal: always has a decimal point, at most 4 decimals.
static func _num(v: float) -> String:
	var s := "%.4f" % v
	s = s.rstrip("0")
	if s.ends_with("."):
		s += "0"
	return "0.0" if s == "-0.0" else s


static func _all_floats(parts: PackedStringArray) -> bool:
	for p in parts:
		if not p.strip_edges().is_valid_float():
			return false
	return true
