extends Node

const FOLDER := "res://assets/audio/%s.wav"

func play(sound: String, volume_db: float = -8.0, pitch: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var stream := _stream(sound)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func stop_all() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			player.stop()
			player.stream = null

func _stream(sound: String) -> AudioStream:
	var path := FOLDER % sound
	if not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream
