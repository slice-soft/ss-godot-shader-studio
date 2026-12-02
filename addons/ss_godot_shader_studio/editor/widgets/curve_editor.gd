## Inline curve editor for the Float Curve node.
##   drag a point      move it (x stays between its neighbours)
##   click empty area  add a point
##   right-click       remove a point (at least two stay)
## The view covers x 0..1 and y 0..1. Emits `points_changed` on release.
@tool
extends VBoxContainer

signal points_changed(points: String)
signal mode_changed(mode: String)

const POINT_RADIUS := 4.5
const PAD := 6.0

var _points: Array = []   # [Vector2], sorted by x
var _mode: String = "smooth"
var _drag: int = -1
var _hover: int = -1

var _canvas: Control
var _mode_option: OptionButton


func _init() -> void:
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(200, 120)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.tooltip_text = "Click: add point · Drag: move · Right-click: remove"
	_canvas.draw.connect(_draw_curve)
	_canvas.gui_input.connect(_on_canvas_input)
	add_child(_canvas)

	_mode_option = OptionButton.new()
	for m in RampCurve.CURVE_MODES:
		_mode_option.add_item(m.capitalize())
	_mode_option.item_selected.connect(func(i: int) -> void:
		_mode = RampCurve.CURVE_MODES[i]
		_canvas.queue_redraw()
		mode_changed.emit(_mode)
	)
	add_child(_mode_option)


func set_curve(points_text: String, mode: String) -> void:
	_points = RampCurve.parse_points(points_text)
	if _points.size() == 1:
		_points.append(Vector2(1.0, _points[0].y))
	_mode = mode if RampCurve.CURVE_MODES.has(mode) else "smooth"
	_mode_option.select(RampCurve.CURVE_MODES.find(_mode))
	_canvas.queue_redraw()


func get_points_text() -> String:
	return RampCurve.points_to_string(_points)


# ---------------------------------------------------------------------------

func _area() -> Rect2:
	return Rect2(PAD, PAD, _canvas.size.x - PAD * 2.0, _canvas.size.y - PAD * 2.0)


func _to_screen(p: Vector2) -> Vector2:
	var a := _area()
	return Vector2(a.position.x + p.x * a.size.x, a.end.y - clampf(p.y, -0.1, 1.1) * a.size.y)


func _to_curve(s: Vector2) -> Vector2:
	var a := _area()
	return Vector2(clampf((s.x - a.position.x) / a.size.x, 0.0, 1.0),
			clampf((a.end.y - s.y) / a.size.y, 0.0, 1.0))


func _draw_curve() -> void:
	var a := _area()
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(0.1, 0.1, 0.12))
	for i in 5:
		var f := i / 4.0
		var grid := Color(1, 1, 1, 0.12 if i % 4 != 0 else 0.25)
		_canvas.draw_line(Vector2(a.position.x + f * a.size.x, a.position.y),
				Vector2(a.position.x + f * a.size.x, a.end.y), grid)
		_canvas.draw_line(Vector2(a.position.x, a.position.y + f * a.size.y),
				Vector2(a.end.x, a.position.y + f * a.size.y), grid)
	var line := PackedVector2Array()
	var steps := int(a.size.x)
	for i in steps + 1:
		var x := float(i) / steps
		line.append(_to_screen(Vector2(x, RampCurve.sample_curve(_points, _mode, x))))
	_canvas.draw_polyline(line, Color(0.95, 0.75, 0.3), 2.0, true)
	for i in _points.size():
		var c := Color.WHITE if i == _drag or i == _hover else Color(0.85, 0.85, 0.85)
		_canvas.draw_circle(_to_screen(_points[i]), POINT_RADIUS, c)
		_canvas.draw_arc(_to_screen(_points[i]), POINT_RADIUS, 0, TAU, 16, Color(0, 0, 0, 0.8), 1.0)


func _point_at(s: Vector2) -> int:
	for i in _points.size():
		if _to_screen(_points[i]).distance_to(s) <= POINT_RADIUS + 3.0:
			return i
	return -1


func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_drag = _point_at(mb.position)
			if _drag < 0:
				var p := _to_curve(mb.position)
				_points.append(p)
				_points.sort()
				_drag = _points.find(p)
			_canvas.queue_redraw()
			_canvas.accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _drag >= 0:
			_drag = -1
			_canvas.queue_redraw()
			points_changed.emit(get_points_text())
			_canvas.accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var i := _point_at(mb.position)
			if i >= 0 and _points.size() > 2:
				_points.remove_at(i)
				_canvas.queue_redraw()
				points_changed.emit(get_points_text())
			_canvas.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag >= 0:
			var p := _to_curve(mm.position)
			# Keep x order: a point can't pass its neighbours.
			var lo: float = _points[_drag - 1].x if _drag > 0 else 0.0
			var hi: float = _points[_drag + 1].x if _drag < _points.size() - 1 else 1.0
			p.x = clampf(p.x, lo, hi)
			_points[_drag] = p
			_canvas.queue_redraw()
			_canvas.accept_event()
		else:
			var h := _point_at(mm.position)
			if h != _hover:
				_hover = h
				_canvas.queue_redraw()
