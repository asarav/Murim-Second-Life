extends Node2D

## Environment motion review harness. Builds the village with the same
## WorldBuilder the game uses, then saves frames of the real scene a fraction of
## a second apart so cloud drift, water ripple and grass sway can be read.
##
##   godot --path . --resolution 1280x720 res://tools/env_capture.tscn
##
## Frames land in captures/ under the user temp folder. Pass
## `--capture-dir=<path>` to change it and `--camera=x,y` to move the view.
## The run prints one MOTION line per frame pair with the changed pixel count
## inside the water, foliage and cloud regions, then a MOTION_SUMMARY line. It
## exits with status 1 when a region never changes across the run.

const CaptureUtil = preload("res://tools/capture_util.gd")
const FRAMES := 16
const SPACING := 0.15
const REGIONS := ["water", "foliage", "clouds", "wind"]

var _out := ""


func _ready() -> void:
	_out = CaptureUtil.capture_dir("captures")
	var scene_name := CaptureUtil.argument("--scene=", "village")
	var battle := scene_name == "battle"
	var map_id := "qinghe_wilds" if scene_name == "wilds" else "village"
	var world: Node2D
	if battle:
		# BattleStage2D is a Control, so mount it inside a plain node.
		var stage := BattleStage2D.new()
		stage.name = "Stage"
		stage.size = Vector2(640.0, 360.0)
		add_child(stage)
		stage.build()
	else:
		world = Node2D.new()
		world.name = "World"
		world.y_sort_enabled = true
		add_child(world)
		WorldBuilder.build(world, MapContent.load_map(map_id))
	var camera: Camera2D = null
	if not battle:
		# The battle stage is a Control and draws in canvas space, so it must not
		# be moved by the capture camera.
		camera = Camera2D.new()
		camera.name = "CaptureCamera"
		camera.position = _camera_position(map_id)
		add_child(camera)
		camera.make_current()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().create_timer(0.6).timeout
	# Pump one full frame interval and throw it away: the first read of the
	# viewport can repeat the boot frame, which would show up as a still pair.
	for wait in 3:
		await RenderingServer.frame_post_draw
	await get_tree().create_timer(SPACING).timeout
	if world != null:
		var lit_sprites := 0
		var normal_maps := 0
		var specular_maps := 0
		for child in world.get_children():
			if child is Sprite2D:
				var texture: Texture2D = (child as Sprite2D).texture
				if texture is CanvasTexture:
					lit_sprites += 1
					if (texture as CanvasTexture).normal_texture != null:
						normal_maps += 1
					if (texture as CanvasTexture).specular_texture != null:
						specular_maps += 1
		print("LIGHTING lit_sprites=%d normal_maps=%d specular_maps=%d" % [
			lit_sprites, normal_maps, specular_maps])
	var world_regions: Dictionary = _collect_regions(world) if world != null else {}
	var pixel_regions := {}
	var previous := PackedByteArray()
	var moved := {}
	var minimum := {}
	for name in REGIONS:
		moved[name] = 0
		minimum[name] = -1
	for frame in FRAMES:
		for wait in 3:
			await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.save_png("%s/%s_%d.png" % [_out, "battle" if battle else map_id, frame])
		var pixels := image.duplicate() as Image
		pixels.convert(Image.FORMAT_RGB8)
		var bytes := pixels.get_data()
		if pixel_regions.is_empty() and not world_regions.is_empty():
			pixel_regions = _pixel_regions(world_regions, camera.position,
				get_viewport().get_visible_rect().size, Vector2(pixels.get_size()))
		if not previous.is_empty():
			var counts := {}
			for name in REGIONS:
				var changed := _changed_pixels(previous, bytes, pixels.get_size(),
					pixel_regions.get(name, []))
				counts[name] = changed
				if changed > 0:
					moved[name] += 1
				if minimum[name] < 0 or changed < minimum[name]:
					minimum[name] = changed
			print("MOTION %d->%d water=%d foliage=%d clouds=%d wind=%d" % [
				frame - 1, frame, counts["water"], counts["foliage"], counts["clouds"],
				counts["wind"]])
		previous = bytes
		await get_tree().create_timer(SPACING).timeout
	print("CAPTURE_DIR %s" % _out)
	if camera != null:
		print("CAMERA %s" % camera.position)
	var water: Node = world.get_node_or_null("Water") if world != null else null
	if water is AnimatedSprite2D:
		print("WATER pos=%s scale=%s frames=%s playing=%s" % [
			water.position, water.scale, water.sprite_frames.get_frame_count("play"),
			water.is_playing()])
	if world != null:
		var still := false
		for name in REGIONS:
			if int(moved[name]) == 0:
				still = true
		print("MOTION_SUMMARY pairs=%d water=%d/%d foliage=%d/%d clouds=%d/%d wind=%d/%d" % [
			FRAMES - 1, moved["water"], FRAMES - 1, moved["foliage"], FRAMES - 1,
			moved["clouds"], FRAMES - 1, moved["wind"], FRAMES - 1])
		print("MOTION_MIN water=%d foliage=%d clouds=%d wind=%d" % [
			minimum["water"], minimum["foliage"], minimum["clouds"], minimum["wind"]])
		if still:
			push_error("a scenery region did not move in %d frames" % FRAMES)
			get_tree().quit(1)
			return
	get_tree().quit()


func _collect_regions(world: Node2D) -> Dictionary:
	## World-space rects of the drawn water, swaying foliage, cloud band and wind.
	var regions := {}
	for name in REGIONS:
		regions[name] = []
	var water := world.get_node_or_null("Water") as AnimatedSprite2D
	if water != null:
		regions["water"].append(_sprite_rect(water))
	for child in world.get_children():
		if child is ScenerySway:
			regions["foliage"].append(_sprite_rect(child))
		elif child is CloudLayer:
			for cloud in child.get_children():
				if cloud is Sprite2D:
					var cloud_rect := Rect2(cloud.position, cloud.region_rect.size)
					regions["clouds"].append(cloud_rect.grow(4.0))
		elif child is WindLayer:
			for wisp in child.get_children():
				if wisp is AnimatedSprite2D:
					regions["wind"].append(_sprite_rect(wisp))
	return regions


func _sprite_rect(sprite: AnimatedSprite2D) -> Rect2:
	var texture := sprite.sprite_frames.get_frame_texture("play", 0)
	if texture == null:
		return Rect2(sprite.position, Vector2.ZERO)
	# The pond sheet is drawn larger than its 64x32 cell and wind wisps are
	# scaled down, so measure the transformed rect the scene actually draws.
	var size := texture.get_size() * sprite.scale
	var centring: Vector2 = size * 0.5 if sprite.centered else Vector2.ZERO
	var top_left: Vector2 = sprite.position + sprite.offset * sprite.scale - centring
	return Rect2(top_left, size).grow(4.0)


func _pixel_regions(world_regions: Dictionary, camera_position: Vector2,
		view_size: Vector2, image_size: Vector2) -> Dictionary:
	var scale := image_size / view_size
	var bounds := Rect2(Vector2.ZERO, image_size)
	var result := {}
	for name in REGIONS:
		var rects: Array[Rect2i] = []
		for item in world_regions.get(name, []):
			var rect: Rect2 = item
			var top_left: Vector2 = (rect.position - camera_position + view_size * 0.5) * scale
			var clipped := Rect2(top_left, rect.size * scale).intersection(bounds)
			if clipped.size.x >= 2.0 and clipped.size.y >= 2.0:
				rects.append(Rect2i(int(clipped.position.x), int(clipped.position.y),
					int(clipped.size.x), int(clipped.size.y)))
		result[name] = rects
	return result


func _changed_pixels(previous: PackedByteArray, current: PackedByteArray,
		size: Vector2i, rects: Array) -> int:
	var stride := size.x * 3
	var changed := 0
	for rect in rects:
		var area: Rect2i = rect
		for y in range(area.position.y, area.end.y, 2):
			var row := y * stride
			for x in range(area.position.x, area.end.x, 2):
				var index := row + x * 3
				var delta := absi(previous[index] - current[index]) \
					+ absi(previous[index + 1] - current[index + 1]) \
					+ absi(previous[index + 2] - current[index + 2])
				if delta > 24:
					changed += 1
	return changed


func _camera_position(map_id: String = "village") -> Vector2:
	var text := CaptureUtil.argument("--camera=", "")
	if text.is_empty():
		return Vector2(320.0, 440.0) if map_id == "qinghe_wilds" else Vector2(320.0, 300.0)
	var parts := text.split(",")
	return Vector2(float(parts[0]), float(parts[1]))
