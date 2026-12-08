## Interactive 3D showcase: builds the island and the grass at runtime, feeds the
## player position to the fog and grass shaders and switches post-processes.
##
## Keys: WASD move · Shift run · Space jump · Q/E or right-drag rotate camera ·
## wheel zoom · F shield · R dissolve statues · 1 none · 2 Game Boy · 3 watercolor
extends Node3D

const ISLAND := 64.0
const RES := 110
const GRASS_COUNT := 30000

@export var post_mode := 0  ## 0 none, 1 Game Boy, 2 watercolor line art
@export var start_yaw := PI  ## initial camera yaw (PI looks from the island out to sea)
@export var shield_on := false
@export var start_position := Vector3(0, 0, 12)
@export_range(0.0, 1.0) var dissolve_preview := 0.0  ## initial statue threshold

@onready var player: CharacterBody3D = $Player
@onready var rig: Node3D = $CameraRig
@onready var cam: Camera3D = $CameraRig/Camera3D
@onready var hud: Label = $HUD/Label

var _noise := FastNoiseLite.new()
var _fog_mat: ShaderMaterial
var _grass_mat: ShaderMaterial
var _yaw := 0.0
var _zoom := 1.0
var _dissolved := false
var _tween: Tween


func _ready() -> void:
	_noise.seed = 11
	_noise.frequency = 0.045
	_noise.fractal_octaves = 4
	_build_terrain()
	_scatter_grass()
	for s in $Statues.get_children():
		s.position.y = height_at(s.position.x, s.position.z) + 1.0
	_yaw = start_yaw
	$Player/Shield.visible = shield_on
	for s in $Statues.get_children():
		(s.material_override as ShaderMaterial).set_shader_parameter("threshold", dissolve_preview)
	player.global_position = start_position
	player.global_position.y = maxf(height_at(start_position.x, start_position.z), 0.0) + 0.2
	rig.global_position = player.global_position
	_fog_mat = $FogVolume.material
	_grass_mat = $Grass.material_override
	set_post_mode(post_mode)


## Island height: noisy hills in the middle, beaches around, sea floor outside.
func height_at(x: float, z: float) -> float:
	var r := Vector2(x, z).length() / (ISLAND * 0.5)
	var shape := 1.0 - smoothstep(0.3, 1.0, r)
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	return shape * (1.6 + n * 6.5) - 1.3 - (1.0 - shape) * 1.6


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := ISLAND * 1.6
	var step := size / RES
	for j in RES + 1:
		for i in RES + 1:
			var x := -size * 0.5 + i * step
			var z := -size * 0.5 + j * step
			st.set_uv(Vector2(float(i) / RES, float(j) / RES))
			st.add_vertex(Vector3(x, height_at(x, z), z))
	for j in RES:
		for i in RES:
			var a := j * (RES + 1) + i
			var b := a + 1
			var c := a + RES + 1
			var d := c + 1
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(b); st.add_index(d); st.add_index(c)
	st.generate_normals()
	var mesh := st.commit()
	$Terrain.mesh = mesh
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	$Terrain.add_child(body)


## Two crossed quads; UV.y = 0 at the tip, 1 at the root.
func _blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.035
	var h := 0.45
	for axis in [Vector3.RIGHT, Vector3.BACK]:
		var l: Vector3 = -axis * w
		var r: Vector3 = axis * w
		var t := Vector3(0, h, 0)
		for v in [[l, Vector2(0, 1)], [r, Vector2(1, 1)], [t, Vector2(0.5, 0)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()


func _scatter_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var xforms: Array[Transform3D] = []
	var tries := 0
	while xforms.size() < GRASS_COUNT and tries < GRASS_COUNT * 6:
		tries += 1
		var x := rng.randf_range(-ISLAND * 0.5, ISLAND * 0.5)
		var z := rng.randf_range(-ISLAND * 0.5, ISLAND * 0.5)
		var y := height_at(x, z)
		if y < 1.3 or y > 4.3:
			continue
		var s := rng.randf_range(0.6, 1.2)
		xforms.append(Transform3D(Basis().scaled(Vector3(1.0, s, 1.0)), Vector3(x, y - 0.03, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _blade_mesh()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	$Grass.multimesh = mm


func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_Q): _yaw += 1.8 * delta
	if Input.is_key_pressed(KEY_E): _yaw -= 1.8 * delta
	rig.global_position = rig.global_position.lerp(player.global_position, 1.0 - exp(-8.0 * delta))
	rig.rotation.y = _yaw
	cam.position = Vector3(0, 4.5, 8.5) * _zoom
	player.camera_yaw = _yaw
	var p := player.global_position
	_fog_mat.set_shader_parameter("clear_center", p + Vector3(0, 0.8, 0))
	_grass_mat.set_shader_parameter("player_position", p)
	hud.text = "WASD move · Shift run · Space jump · Q/E or right-click turn · wheel zoom\n" \
		+ "F shield · R dissolve statues · 1 none · 2 Game Boy · 3 watercolor\n" \
		+ "Post: %s" % ["none", "Game Boy", "watercolor + line art"][post_mode]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= event.relative.x * 0.006
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _zoom = maxf(0.4, _zoom - 0.08)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _zoom = minf(2.5, _zoom + 0.08)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: set_post_mode(0)
			KEY_2: set_post_mode(1)
			KEY_3: set_post_mode(2)
			KEY_F: $Player/Shield.visible = not $Player/Shield.visible
			KEY_R: toggle_dissolve()


func set_post_mode(mode: int) -> void:
	post_mode = mode
	$PostFX/GameBoy.visible = mode == 1
	$CameraRig/Camera3D/WatercolorPost.visible = mode == 2


func toggle_dissolve() -> void:
	_dissolved = not _dissolved
	if _tween: _tween.kill()
	_tween = create_tween().set_parallel(true)
	var i := 0
	for s in $Statues.get_children():
		var m: ShaderMaterial = s.material_override
		var from := _param(m, "threshold")
		_tween.tween_method(func(v): m.set_shader_parameter("threshold", v),
			from, 1.0 if _dissolved else 0.0, 1.6).set_delay(i * 0.25)
		i += 1


## Current value of a shader uniform, or the shader's default when the material
## leaves it unset (get_shader_parameter returns null then).
func _param(m: ShaderMaterial, uniform: StringName) -> float:
	var v = m.get_shader_parameter(uniform)
	if v == null:
		v = RenderingServer.shader_get_parameter_default(m.shader.get_rid(), uniform)
	return float(v) if v != null else 0.0
