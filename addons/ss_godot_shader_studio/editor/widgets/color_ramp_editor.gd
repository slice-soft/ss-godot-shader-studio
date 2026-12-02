## Inline gradient editor for the Color Ramp node (Blender-style).
##   click a handle    select it (its colour shows in the picker below)
##   drag a handle     move the stop
##   click the bar     add a stop with the colour already there
##   right-click       remove a handle (at least one stays)
## Emits `stops_changed` with the serialized stops when an edit is committed.
@tool
extends VBoxContainer

signal stops_changed(stops: String)
signal interpolation_changed(mode: String)

const BAR_HEIGHT := 22.0
const HANDLE_HEIGHT := 12.0
const HANDLE_HALF := 6.0

var _stops: Array = []          # [{pos, color}] — kept sorted
var _mode: String = "linear"
var _selected: int = 0
var _dragging: bool = false

var _canvas: Control
var _picker: ColorPickerButton
var _pos_label: Label
var _mode_option: OptionButton


func _init() -> void:
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(200, BAR_HEIGHT + HANDLE_HEIGHT + 2)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.tooltip_text = "Click: add stop · Drag: move · Right-click: remove"
	_canvas.draw.connect(_draw_ramp)
	_canvas.gui_input.connect(_on_canvas_input)
	add_child(_canvas)

	var row := HBoxContainer.new()
	_picker = ColorPickerButton.new()
	_picker.custom_minimum_size = Vector2(56, 0)
	_picker.edit_alpha = true
	_picker.color_changed.connect(_on_picker_changed)
	_picker.popup_closed.connect(_commit)
	row.add_child(_picker)
	_pos_label = Label.new()
	_pos_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_pos_label)
	_mode_option = OptionButton.new()
	for m in RampCurve.RAMP_MODES:
		_mode_option.add_item(m.capitalize())
	_mode_option.item_selected.connect(func(i: int) -> void:
		_mode = RampCurve.RAMP_MODES[i]
		_canvas.queue_redraw()
		interpolation_changed.emit(_mode)
	)
	row.add_child(_mode_option)
	add_child(row)


func set_ramp(stops_text: String, mode: String) -> void:
	_stops = RampCurve.parse_stops(stops_text)
	_mode = mode if RampCurve.RAMP_MODES.has(mode) else "linear"
	_mode_option.select(RampCurve.RAMP_MODES.find(_mode))
	_selected = clampi(_selected, 0, _stops.size() - 1)
	_sync_selection()


func get_stops_text() -> String:
	return RampCurve.stops_to_string(_stops)


# ---------------------------------------------------------------------------

func _bar_rect() -> Rect2:
	return Rect2(HANDLE_HALF, 0, _canvas.size.x - HANDLE_HALF * 2.0, BAR_HEIGHT)


func _draw_ramp() -> void:
	var bar := _bar_rect()
	var steps := int(bar.size.x)
	for i in steps:
		var t := float(i) / maxf(steps - 1, 1)
		var c := RampCurve.sample_ramp(_stops, _mode, t)
		# Alpha shown over a dark/light checker so transparent stops read.
		var checker := Color(0.35, 0.35, 0.35) if (i / 6) % 2 == 0 else Color(0.55, 0.55, 0.55)
		_canvas.draw_rect(Rect2(bar.position.x + i, 0, 1, BAR_HEIGHT), checker.lerp(Color(c, 1.0), c.a))
	_canvas.draw_rect(bar, Color(0, 0, 0, 0.6), false, 1.0)
	for i in _stops.size():
		var x: float = bar.position.x + _stops[i]["pos"] * bar.size.x
		var top := BAR_HEIGHT + 1
		var tri := PackedVector2Array([Vector2(x, top), Vector2(x - HANDLE_HALF, top + HANDLE_HEIGHT),
				Vector2(x + HANDLE_HALF, top + HANDLE_HEIGHT)])
		_canvas.draw_colored_polygon(tri, Color(_stops[i]["color"], 1.0))
		var outline := Color.WHITE if i == _selected else Color(0, 0, 0, 0.8)
		_canvas.draw_polyline(tri + PackedVector2Array([tri[0]]), outline, 1.5 if i == _selected else 1.0)


func _handle_at(p: Vector2) -> int:
	var bar := _bar_rect()
	var best := -1
	var best_d := HANDLE_HALF + 2.0
	for i in _stops.size():
		var d: float = absf(bar.position.x + _stops[i]["pos"] * bar.size.x - p.x)
		if d <= best_d and p.y >= BAR_HEIGHT - 4:
			best = i
			best_d = d
	return best


func _pos_at(x: float) -> float:
	var bar := _bar_rect()
	return clampf((x - bar.position.x) / maxf(bar.size.x, 1.0), 0.0, 1.0)


func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var h := _handle_at(mb.position)
			if h < 0:
				var pos := _pos_at(mb.position.x)
				_stops.append({"pos": pos, "color": RampCurve.sample_ramp(_stops, _mode, pos)})
				_sort_keep(_stops.size() - 1)
				_commit()
			else:
				_selected = h
				_sync_selection()
			_dragging = true
			_canvas.accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _dragging:
			_dragging = false
			_commit()
			_canvas.accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var h := _handle_at(mb.position)
			if h >= 0 and _stops.size() > 1:
				_stops.remove_at(h)
				_selected = clampi(_selected, 0, _stops.size() - 1)
				_sync_selection()
				_commit()
			_canvas.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_stops[_selected]["pos"] = _pos_at((event as InputEventMouseMotion).position.x)
		_sort_keep(_selected)
		_canvas.accept_event()


## Re-sorts the stops while keeping stop `index` selected.
func _sort_keep(index: int) -> void:
	var keep: Dictionary = _stops[index]
	_stops.sort_custom(func(a, b): return a["pos"] < b["pos"])
	_selected = _stops.find(keep)
	_sync_selection()


func _sync_selection() -> void:
	if _stops.is_empty():
		return
	_picker.color = _stops[_selected]["color"]
	_pos_label.text = " %.2f" % _stops[_selected]["pos"]
	_canvas.queue_redraw()


func _on_picker_changed(c: Color) -> void:
	_stops[_selected]["color"] = c
	_canvas.queue_redraw()


func _commit() -> void:
	stops_changed.emit(get_stops_text())
