## Minimal third-person controller for the showcase: WASD / arrows move relative to
## the camera, Space jumps, Shift runs.
extends CharacterBody3D

@export var speed := 5.0
@export var run_multiplier := 1.8
@export var jump_velocity := 5.5

var camera_yaw := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_key_pressed(KEY_SPACE):
		velocity.y = jump_velocity

	var input := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): input.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): input.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): input.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): input.x += 1
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_yaw).normalized()
	var s := speed * (run_multiplier if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	velocity.x = dir.x * s
	velocity.z = dir.z * s
	if dir.length() > 0.01:
		$Body.rotation.y = lerp_angle($Body.rotation.y, atan2(dir.x, dir.z), 10.0 * delta)
	move_and_slide()
	if global_position.y < -20.0:
		global_position = Vector3(2, 8, 6)
		velocity = Vector3.ZERO
