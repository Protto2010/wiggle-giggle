extends Control
## Ending screen, shown after the boss dies.

const MENU_SCENE := "res://PrefabsAndScenes/Scenes/Main menu.tscn"

func _ready() -> void:
	%MenuButton.pressed.connect(func(): get_tree().change_scene_to_file(MENU_SCENE))
	%QuitButton.pressed.connect(func(): get_tree().quit())
	%MenuButton.grab_focus()
