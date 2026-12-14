class_name Scenery
extends RefCounted

## Turns a horizontal AI-drawn scenery sheet into a playing AnimatedSprite2D.

static func frame_size(path: String, frames: int) -> Vector2:
	var texture := load(path) as Texture2D
	if texture == null:
		push_error("Missing scenery sheet %s" % path)
		return Vector2.ZERO
	return Vector2(texture.get_width() / float(frames), texture.get_height())


static func sprite_frames(path: String, frames: int, fps: float) -> SpriteFrames:
	var texture := load(path) as Texture2D
	if texture == null or frames < 1:
		push_error("Missing scenery sheet %s" % path)
		return null
	var cell := Vector2i(texture.get_width() / frames, texture.get_height())
	var set := SpriteFrames.new()
	set.remove_animation("default")
	set.add_animation("play")
	set.set_animation_loop("play", true)
	set.set_animation_speed("play", fps)
	for index in range(frames):
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(Vector2(index * cell.x, 0), Vector2(cell))
		set.add_frame("play", frame)
	return set


static func animated(path: String, frames: int, fps: float) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = sprite_frames(path, frames, fps)
	sprite.play("play")
	return sprite


static func swaying(path: String, frames: int, fps: float, amplitude: float,
		speed: float, phase: float = 0.0) -> AnimatedSprite2D:
	## Drawn frames plus a wind lean, so the prop never sits on a held cell.
	var sprite := ScenerySway.new()
	sprite.sprite_frames = sprite_frames(path, frames, fps)
	sprite.amplitude = amplitude
	sprite.speed = speed
	sprite.phase = phase
	sprite.play("play")
	return sprite
