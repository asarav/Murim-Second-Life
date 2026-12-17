extends Node

## Looping scene music. One generated track per place, faded on every change.
##
## The tracks are WAV loops built by `tools/art/audio.py`. The player fades the
## old track out, swaps the stream and fades the new one in, so a map change or
## an encounter never cuts the music dead.

const TRACKS := {
	"village": "res://assets/audio/theme_village.wav",
	"inn": "res://assets/audio/theme_inn.wav",
	"wilds": "res://assets/audio/theme_wilds.wav",
	"battle": "res://assets/audio/theme_battle.wav",
}
const FADE := 0.55
const TARGET_DB := -17.0

var current: String = ""

var _player: AudioStreamPlayer
var _tween: Tween


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "Track"
	_player.volume_db = -60.0
	add_child(_player)


func play(track: String) -> void:
	if track == current:
		return
	current = track
	var path: String = TRACKS.get(track, "")
	print("MUSIC %s %s" % [track, path])
	if DisplayServer.get_name() == "headless" or path.is_empty():
		return
	var stream := _looped(path)
	if stream == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _player.playing:
		_tween = create_tween()
		_tween.tween_property(_player, "volume_db", -60.0, FADE * 0.5)
		await _tween.finished
		if not is_inside_tree():
			return
	_player.stream = stream
	_player.volume_db = -60.0
	_player.play()
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", TARGET_DB, FADE)


func stop() -> void:
	current = ""
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _player != null:
		_player.stop()
		_player.stream = null

## Release the active playback before the tree tears down, so quitting while a
## track plays leaves no stream playback behind at engine exit.
func _exit_tree() -> void:
	stop()


func _looped(path: String) -> AudioStream:
	var stream := load(path) as AudioStream
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
		return wav
	return stream
