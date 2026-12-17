extends RefCounted

## Shared helpers for the capture and play-test harnesses under tools/.


## Reads `--name=value` from the user arguments, then the engine arguments.
static func argument(prefix: String, fallback: String) -> String:
	for item in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if item.begins_with(prefix):
			return item.trim_prefix(prefix)
	return fallback


## Resolves `--capture-dir=` (or a per-harness folder under user://) and
## creates it before any capture writes a frame.
static func capture_dir(fallback_name: String) -> String:
	var path := argument("--capture-dir=",
		OS.get_user_data_dir().path_join(fallback_name))
	DirAccess.make_dir_recursive_absolute(path)
	return path


## Waits for the drawn frame to reach the viewport, then saves one PNG.
static func save_frame(tree: SceneTree, path: String) -> void:
	for wait in 3:
		await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)
