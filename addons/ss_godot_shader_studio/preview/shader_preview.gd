@tool
extends SubViewportContainer

@onready var _node3d: Node3D               = $SubViewport/Node3D
@onready var _mesh: MeshInstance3D         = $SubViewport/Node3D/MeshInstance3D
@onready var _camera: Camera3D             = $SubViewport/Node3D/Camera3D
@onready var _light: DirectionalLight3D    = $SubViewport/Node3D/DirectionalLight3D

# 2D preview — created dynamically so the scene file stays unchanged.
# We use a SubViewportContainer (Control) so .visible works correctly.
var _container_2d: SubViewportContainer = null
var _viewport_2d: SubViewport           = null
var _bg_rect: TextureRect               = null  # 3D scene texture so hint_screen_texture has content
var _color_rect: ColorRect              = null

# Channel / UV visualization modes for the 3D preview
enum PreviewMode { FULL, CHANNEL_R, CHANNEL_G, CHANNEL_B, ALPHA, UV }
var _mode: PreviewMode = PreviewMode.FULL

# Cached shader code for mode switching
var _last_shader_code: String = ""

# Orbit camera state
var _dragging: bool        = false
var _last_mouse: Vector2   = Vector2.ZERO
var _orbit_az: float       = 0.0
var _orbit_el: float       = deg_to_rad(15.0)
var _orbit_dist: float     = 2.5
const _ORBIT_SPEED: float  = 0.007
const _ZOOM_SPEED: float   = 0.25
const _MIN_DIST: float     = 0.4
const _MAX_DIST: float     = 8.0

# Preview mesh type
enum PreviewMeshType { CAPSULE, SPHERE, BOX, PLANE, TORUS, CYLINDER }
var _mesh_type: PreviewMeshType = PreviewMeshType.CAPSULE

# Sky / fog previews: the graph becomes the preview world's sky, or the material
# of a fog volume around the mesh.
var _world_env: WorldEnvironment = null
var _fog_volume: FogVolume = null
var _notice: Label = null
var _neutral_material: StandardMaterial3D = null
const FOG_NEEDS_FORWARD_PLUS := "Fog preview needs the Forward+ renderer (volumetric fog)."

# Toolbar buttons
var _toolbar: HBoxContainer = null
var _mode_dropdown: OptionButton = null
const MODE_LABELS := ["Full", "R", "G", "B", "Alpha", "UV"]


func _ready() -> void:
	stretch = true
	_light.position = Vector3(1.0, 2.0, 1.0)
	_light.look_at(Vector3.ZERO, Vector3.UP)
	_light.light_energy = 1.2
	_update_camera()

	# Build 2D preview using a SubViewportContainer (Control → has .visible)
	_container_2d = SubViewportContainer.new()
	_container_2d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_container_2d.stretch = true
	_container_2d.visible = false
	_container_2d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container_2d)

	_viewport_2d = SubViewport.new()
	_viewport_2d.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport_2d.transparent_bg = true
	_container_2d.add_child(_viewport_2d)

	# Background TextureRect showing the 3D scene so hint_screen_texture samples the capsule.
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_viewport_2d.add_child(_bg_rect)

	_color_rect = ColorRect.new()
	_color_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport_2d.add_child(_color_rect)

	_build_environment()
	_build_toolbar()


func _build_environment() -> void:
	# Own 3D world: the sky and fog set up here must never touch the edited scene.
	($SubViewport as SubViewport).own_world_3d = true
	_world_env = WorldEnvironment.new()
	_world_env.environment = Environment.new()
	_node3d.add_child(_world_env)
	_fog_volume = FogVolume.new()
	_fog_volume.size = Vector3(2.4, 2.4, 2.4)
	_fog_volume.visible = false
	_node3d.add_child(_fog_volume)
	_neutral_material = StandardMaterial3D.new()
	_neutral_material.albedo_color = Color(0.8, 0.8, 0.8)
	_neutral_material.metallic = 0.6
	_neutral_material.roughness = 0.25
	_notice = Label.new()
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size = Vector2(220, 0)
	_notice.visible = false
	add_child(_notice)
	_reset_environment()


## Plain background, no sky shader, no fog: what spatial and 2D previews use.
func _reset_environment() -> void:
	var env := _world_env.environment
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.sky = null
	env.volumetric_fog_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_BG
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	_fog_volume.visible = false
	_fog_volume.material = null
	_notice.visible = false


func _show_sky(shader: Shader) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var sky := Sky.new()
	sky.sky_material = mat
	var env := _world_env.environment
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# A shiny neutral mesh shows the sky's lighting and reflections.
	_mesh.material_override = _neutral_material


func _show_fog(shader: Shader) -> void:
	var env := _world_env.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.18, 0.2, 0.24)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0  # only the volume adds fog
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_fog_volume.material = mat
	_fog_volume.visible = true
	_mesh.material_override = _neutral_material
	if not fog_is_supported():
		_notice.text = FOG_NEEDS_FORWARD_PLUS
		_notice.visible = true


static func fog_is_supported() -> bool:
	return str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus")) == "forward_plus"


func _build_toolbar() -> void:
	_toolbar = HBoxContainer.new()
	_toolbar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_toolbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toolbar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_toolbar)

	var dropdown := OptionButton.new()
	dropdown.custom_minimum_size = Vector2(120, 32)
	dropdown.add_theme_font_size_override("font_size", 14)
	var meshes := ["Capsule", "Sphere", "Box", "Plane", "Torus", "Cylinder"]
	for label in meshes:
		dropdown.add_item(label)
	dropdown.selected = 0
	dropdown.item_selected.connect(func(idx: int) -> void: set_preview_mesh_type(idx as PreviewMeshType))
	_toolbar.add_child(dropdown)

	_mode_dropdown = OptionButton.new()
	_mode_dropdown.custom_minimum_size = Vector2(90, 32)
	_mode_dropdown.add_theme_font_size_override("font_size", 14)
	_mode_dropdown.tooltip_text = "Show the full result, one channel, the alpha or the UVs"
	for label in MODE_LABELS:
		_mode_dropdown.add_item(label)
	_mode_dropdown.selected = _mode
	_mode_dropdown.item_selected.connect(func(idx: int) -> void: set_preview_mode(idx as PreviewMode))
	_toolbar.add_child(_mode_dropdown)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = event.pressed
				_last_mouse = event.position
				accept_event()
			MOUSE_BUTTON_WHEEL_UP:
				_orbit_dist = clamp(_orbit_dist - _ZOOM_SPEED, _MIN_DIST, _MAX_DIST)
				_update_camera()
				accept_event()
			MOUSE_BUTTON_WHEEL_DOWN:
				_orbit_dist = clamp(_orbit_dist + _ZOOM_SPEED, _MIN_DIST, _MAX_DIST)
				_update_camera()
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var delta: Vector2 = event.position - _last_mouse
		_last_mouse = event.position
		_orbit_az  -= delta.x * _ORBIT_SPEED
		_orbit_el  += delta.y * _ORBIT_SPEED
		_orbit_el   = clamp(_orbit_el, deg_to_rad(-89.0), deg_to_rad(89.0))
		_update_camera()
		accept_event()


func _update_camera() -> void:
	var x := _orbit_dist * cos(_orbit_el) * sin(_orbit_az)
	var y := _orbit_dist * sin(_orbit_el)
	var z := _orbit_dist * cos(_orbit_el) * cos(_orbit_az)
	_camera.position = Vector3(x, y, z)
	_camera.look_at(Vector3.ZERO, Vector3.UP)


func set_preview_mesh_type(type: PreviewMeshType) -> void:
	_mesh_type = type
	match type:
		PreviewMeshType.CAPSULE:  _mesh.mesh = CapsuleMesh.new()
		PreviewMeshType.SPHERE:   _mesh.mesh = SphereMesh.new()
		PreviewMeshType.BOX:      _mesh.mesh = BoxMesh.new()
		PreviewMeshType.PLANE:    _mesh.mesh = PlaneMesh.new()
		PreviewMeshType.TORUS:    _mesh.mesh = TorusMesh.new()
		PreviewMeshType.CYLINDER: _mesh.mesh = CylinderMesh.new()


func apply_shader(shader_code: String) -> void:
	_last_shader_code = shader_code
	_apply_with_mode(shader_code, _mode)


func apply_texture_uniforms(textures: Dictionary) -> void:
	var mat := _mesh.material_override
	if mat == null or not mat is ShaderMaterial:
		return
	for param_name in textures:
		var path := str(textures[param_name])
		if path.is_empty():
			continue
		var tex = load(path)
		if tex is Texture2D:
			(mat as ShaderMaterial).set_shader_parameter(param_name, tex)


func set_preview_mode(mode: PreviewMode) -> void:
	_mode = mode
	if _mode_dropdown != null and _mode_dropdown.selected != mode:
		_mode_dropdown.selected = mode
	if not _last_shader_code.is_empty():
		_apply_with_mode(_last_shader_code, _mode)


func get_preview_mode() -> PreviewMode:
	return _mode


func _apply_with_mode(shader_code: String, mode: PreviewMode) -> void:
	_reset_environment()
	if shader_code.is_empty():
		_mesh.material_override = null
		if _color_rect:
			_color_rect.material = null
		_node3d.visible = true
		_container_2d.visible = false
		return

	var is_2d := (shader_code.contains("shader_type canvas_item")
			or shader_code.contains("shader_type particles"))
	if shader_code.contains("shader_type sky") or shader_code.contains("shader_type fog"):
		_node3d.visible = true
		_container_2d.visible = false
		var world_shader := Shader.new()
		world_shader.code = shader_code
		if shader_code.contains("shader_type sky"):
			_show_sky(world_shader)
		else:
			_show_fog(world_shader)
		return

	if is_2d:
		# Keep 3D scene rendering — its texture becomes the background for hint_screen_texture.
		_node3d.visible = true
		_container_2d.visible = true
		_bg_rect.texture = ($SubViewport as SubViewport).get_texture()
		var shader := Shader.new()
		shader.code = wrap_with_mode(shader_code, mode)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_color_rect.material = mat
	else:
		_node3d.visible = true
		_container_2d.visible = false
		var display_code := wrap_with_mode(shader_code, mode)
		var shader := Shader.new()
		shader.code = display_code
		var mat := ShaderMaterial.new()
		mat.shader = shader
		_mesh.material_override = mat


## The compiled shader rewritten to show one aspect of its result:
##   R / G / B   that channel as grey      Alpha   the alpha as grey
##   UV          the mesh/sprite UVs as red/green
## The view is added at the end of fragment(), so vertex() and every node still
## run; 3D views are unshaded so lighting does not change the value shown.
## Shaders without a fragment() (sky, fog, particles) are returned unchanged.
static func wrap_with_mode(code: String, mode: PreviewMode) -> String:
	if mode == PreviewMode.FULL:
		return code
	var spatial := code.contains("shader_type spatial;")
	var canvas := code.contains("shader_type canvas_item;")
	if not spatial and not canvas:
		return code
	var line := ""
	match mode:
		PreviewMode.CHANNEL_R, PreviewMode.CHANNEL_G, PreviewMode.CHANNEL_B:
			var c: String = ["r", "g", "b"][mode - PreviewMode.CHANNEL_R]
			line = "ALBEDO = vec3(ALBEDO.%s);" % c if spatial else "COLOR = vec4(vec3(COLOR.%s), 1.0);" % c
		PreviewMode.ALPHA:
			line = "ALBEDO = vec3(ALPHA);\n\tALPHA = 1.0;" if spatial else "COLOR = vec4(vec3(COLOR.a), 1.0);"
		PreviewMode.UV:
			line = "ALBEDO = vec3(UV, 0.0);" if spatial else "COLOR = vec4(UV, 0.0, 1.0);"
	var out := _inject_at_fragment_end(code, "\t// preview: %s\n\t%s\n" % [MODE_LABELS[mode], line])
	if spatial and out != code:
		out = _add_render_mode(out, "unshaded")
	return out


## Inserts `text` just before the closing brace of fragment() ("" when absent).
static func _inject_at_fragment_end(code: String, text: String) -> String:
	var start := code.find("void fragment()")
	if start < 0:
		return code
	var open := code.find("{", start)
	if open < 0:
		return code
	var depth := 0
	for i in range(open, code.length()):
		var ch := code[i]
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return code.substr(0, i) + text + code.substr(i)
	return code


## Adds a render_mode line right after shader_type (Godot accepts several lines,
## not the same mode twice).
static func _add_render_mode(code: String, render_mode: String) -> String:
	if RegEx.create_from_string("render_mode[^;]*\\b%s\\b" % render_mode).search(code) != null:
		return code  # already there: Godot rejects a duplicated render mode
	var start := code.find("shader_type ")
	var end := code.find(";", start)
	if start < 0 or end < 0:
		return code
	return code.substr(0, end + 1) + "\nrender_mode %s;" % render_mode + code.substr(end + 1)
