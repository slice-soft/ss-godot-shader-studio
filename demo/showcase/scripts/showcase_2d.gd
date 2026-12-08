## Interactive 2D showcase. Keys: arrows / A D move · Space hop · R dissolve orbs ·
## 1 none · 2 Game Boy · 3 watercolor.
extends Node2D

@export var post_mode := 0  ## 0 none, 1 Game Boy, 2 watercolor

@onready var player: Sprite2D = $Player
@onready var hud: Label = $HUD/Label

var _dissolved := false
var _vy := 0.0
var _ground_y := 430.0
var _tween: Tween


func _ready() -> void:
	set_post_mode(post_mode)


func _process(delta: float) -> void:
	var dx := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): dx -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): dx += 1
	player.position.x = clampf(player.position.x + dx * 320.0 * delta, 40.0, 1240.0)
	_vy += 1400.0 * delta
	player.position.y = minf(player.position.y + _vy * delta, _ground_y)
	if player.position.y >= _ground_y and Input.is_key_pressed(KEY_SPACE):
		_vy = -560.0
	hud.text = "Arrows / A D move · Space hop · R dissolve orbs\n" \
		+ "1 none · 2 Game Boy · 3 watercolor    Post: %s" % ["none", "Game Boy", "watercolor"][post_mode]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_post_mode(0)
			KEY_2: set_post_mode(1)
			KEY_3: set_post_mode(2)
			KEY_R: toggle_dissolve()


func set_post_mode(mode: int) -> void:
	post_mode = mode
	$PostFX/GameBoy.visible = mode == 1
	$PostFX/Watercolor.visible = mode == 2


func toggle_dissolve() -> void:
	_dissolved = not _dissolved
	if _tween: _tween.kill()
	_tween = create_tween().set_parallel(true)
	var i := 0
	for s in $Dissolvers.get_children():
		var m: ShaderMaterial = s.material
		var from := _param(m, "threshold")
		_tween.tween_method(func(v): m.set_shader_parameter("threshold", v),
			from, 1.0 if _dissolved else 0.0, 1.4).set_delay(i * 0.2)
		i += 1


## Current value of a shader uniform, or the shader's default when the material
## leaves it unset (get_shader_parameter returns null then).
func _param(m: ShaderMaterial, uniform: StringName) -> float:
	var v = m.get_shader_parameter(uniform)
	if v == null:
		v = RenderingServer.shader_get_parameter_default(m.shader.get_rid(), uniform)
	return float(v) if v != null else 0.0
