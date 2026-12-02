## Renders a scene with the real renderer and saves a PNG (used for docs screenshots).
##   SCENE=res://demo/stylized/watercolor_3d.tscn OUT=docs/stylized/img/watercolor_3d.png \
##     godot --path . --script tools/capture_scene.gd
## Optional: HIDE=NodePath,NodePath hides nodes (e.g. the post-process) for before/after
## shots; FRAMES (default 30) is how long to let the scene settle.
extends SceneTree


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	var scene := load(OS.get_environment("SCENE")) as PackedScene
	if scene == null:
		push_error("capture_scene: set SCENE to a .tscn path")
		quit(1)
		return
	var inst := scene.instantiate()
	root.add_child(inst)
	for p in OS.get_environment("HIDE").split(",", false):
		var n := inst.get_node_or_null(NodePath(p))
		if n != null and "visible" in n:
			n.visible = false
	var frames := int(OS.get_environment("FRAMES")) if not OS.get_environment("FRAMES").is_empty() else 30
	for i in frames:
		await process_frame
	var out := OS.get_environment("OUT")
	root.get_texture().get_image().save_png(out)
	print("Saved %s" % out)
	quit()
