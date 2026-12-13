extends CanvasLayer
## Pause menu (autoload "PauseMenu"). P or Esc pauses and unpauses while playing.
## Only works in scenes with a player in them, so the main menu and ending ignore it.

const MENU_SCENE := "res://PrefabsAndScenes/Scenes/Main menu.tscn"
const RETRY_SCENE := "res://PrefabsAndScenes/Scenes/Floor1.tscn"

var _root: Control
var _resume: Button


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS   # has to keep reading keys while the game is paused
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	if _root.visible:
		resume()
	elif _can_pause():
		open()
	get_viewport().set_input_as_handled()


## Pausing makes sense only while playing, and not on top of the death screen.
func _can_pause() -> bool:
	return not get_tree().paused and get_tree().get_first_node_in_group("player") != null


func open() -> void:
	get_tree().paused = true
	_root.visible = true
	_resume.grab_focus()


func resume() -> void:
	_root.visible = false
	get_tree().paused = false


func _leave(scene: String) -> void:
	resume()
	preload("res://Assets/Scripts/health.gd").new_run()
	preload("res://Assets/Scripts/Charmovement.gd").new_run()
	get_tree().change_scene_to_file(scene)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 20)
	_root.add_child(box)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 80)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	box.add_child(title)

	var buttons := [["Resume", resume], ["Restart run", _leave.bind(RETRY_SCENE)], ["Main menu", _leave.bind(MENU_SCENE)]]
	if not OS.has_feature("web"):   # a browser tab can't be closed from the game
		buttons.append(["Quit game", get_tree().quit])
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(380, 76)
		btn.add_theme_font_size_override("font_size", 34)
		btn.pressed.connect(b[1])
		box.add_child(btn)
		if _resume == null:
			_resume = btn

	var help := Label.new()
	help.text = "WASD move  ·  hold SPACE dash  ·  release SPACE throw torso\nGreen arrows = open doors  ·  red bar = beat the bots first  ·  gold = way down\nP / Esc resume"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 24)
	help.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	box.add_child(help)
