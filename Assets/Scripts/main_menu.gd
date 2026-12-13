extends Control
## Main menu: Start loads the game, Quit closes it. No art yet: plain buttons.

const GAME_SCENE := "res://PrefabsAndScenes/Scenes/Start.tscn"

func _ready() -> void:
	%StartButton.pressed.connect(_on_start)
	%QuitButton.pressed.connect(func(): get_tree().quit())
	%StartButton.grab_focus()   # so keyboard / controller works right away

func _on_start() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)
