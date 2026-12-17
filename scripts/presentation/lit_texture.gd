class_name LitTexture
extends RefCounted

## Wraps a generated diffuse sheet with its derived normal and specular maps so
## the scene's PointLight2D lanterns and sun lights brighten the lit side of
## ground, props, actors and scenery, and give shiny materials a stronger
## reflection. Falls back to the plain texture when no maps exist yet.

const PROFILES_PATH := "res://assets/specular/profiles.json"

static var _cache: Dictionary = {}
static var _profiles: Dictionary = {}
static var _profiles_loaded: bool = false


static func normal_path_for(path: String) -> String:
	if not path.begins_with("res://assets/"):
		return ""
	var relative := path.trim_prefix("res://assets/")
	return "res://assets/normals/%s" % relative


static func specular_path_for(path: String) -> String:
	if not path.begins_with("res://assets/"):
		return ""
	var relative := path.trim_prefix("res://assets/")
	return "res://assets/specular/%s" % relative


static func _load_profiles() -> void:
	if _profiles_loaded:
		return
	_profiles_loaded = true
	if not FileAccess.file_exists(PROFILES_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROFILES_PATH))
	if parsed is Dictionary:
		var profiles: Variant = (parsed as Dictionary).get("profiles", {})
		if profiles is Dictionary:
			_profiles = profiles


## Material shininess for a diffuse sprite path. Values above 1 enable the
## specular highlight; higher values make the reflection tighter and glossier.
static func shininess_for(path: String) -> float:
	_load_profiles()
	if not path.begins_with("res://assets/"):
		return 20.0
	var relative := path.trim_prefix("res://assets/")
	var profile: Dictionary = _profiles.get(relative, {})
	return maxf(1.01, float(profile.get("shininess", 20.0)))


static func wrap(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path] as Texture2D
	var diffuse := load(path) as Texture2D
	if diffuse == null:
		return null
	var normal_path := normal_path_for(path)
	var specular_path := specular_path_for(path)
	var has_normal := not normal_path.is_empty() and ResourceLoader.exists(normal_path)
	var has_specular := not specular_path.is_empty() and ResourceLoader.exists(specular_path)
	if not has_normal and not has_specular:
		_cache[path] = diffuse
		return diffuse
	var canvas := CanvasTexture.new()
	canvas.diffuse_texture = diffuse
	if has_normal:
		canvas.normal_texture = load(normal_path) as Texture2D
	if has_specular:
		canvas.specular_texture = load(specular_path) as Texture2D
		canvas.specular_color = Color.WHITE
		canvas.specular_shininess = shininess_for(path)
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cache[path] = canvas
	return canvas


## The diffuse sheet path behind a wrapped texture, for tests and tooling.
static func source_path(texture: Texture2D) -> String:
	if texture is CanvasTexture:
		var canvas := texture as CanvasTexture
		if canvas.diffuse_texture != null:
			return canvas.diffuse_texture.resource_path
	if texture == null:
		return ""
	return texture.resource_path
