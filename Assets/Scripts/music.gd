extends Node
## Background music (autoload "Music"). Picks a track from the scene's file name
## whenever the scene changes, and crossfades between tracks.
## To swap tracks, change the three paths below.

const MENU_TRACK := "res://Assets/Sounds/WhatsApp Audio 2026-12-13 at 16.04.44.mp3"
const GAME_TRACK := "res://Assets/Sounds/WhatsApp Audio 2026-12-12 at 18.20.44.mp3"
const BOSS_TRACK := "res://Assets/Sounds/WhatsApp Audio 2026-12-13 at 18.03.03.mp3"

const MENU_SCENES := ["Main menu", "Ending"]
const BOSS_SCENES := ["Bossfight", "Bossroom"]

@export var volume_db := -6.0
const FADE := 1.0

var _player: AudioStreamPlayer
var _current := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps playing while the game is paused
	_player = _new_player()
	get_tree().scene_changed.connect(_on_scene_changed)
	_on_scene_changed.call_deferred()

func _new_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = volume_db
	add_child(p)
	return p

func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var scene_name := scene.scene_file_path.get_file().get_basename()
	if scene_name in MENU_SCENES:
		play(MENU_TRACK)
	elif scene_name in BOSS_SCENES:
		play(BOSS_TRACK)
	else:
		play(GAME_TRACK)

## Fades to `path`. Does nothing if that track is already playing.
func play(path: String) -> void:
	if path == _current:
		return
	_current = path
	var stream := load(path) as AudioStream
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		stream.loop = true
	var old := _player
	_player = _new_player()
	_player.stream = stream
	_player.volume_db = -40.0
	_player.play()
	create_tween().tween_property(_player, "volume_db", volume_db, FADE)
	if old.playing:
		var t := create_tween()
		t.tween_property(old, "volume_db", -40.0, FADE)
		t.tween_callback(old.queue_free)
	else:
		old.queue_free()

func stop() -> void:
	_current = ""
	create_tween().tween_property(_player, "volume_db", -40.0, FADE)
