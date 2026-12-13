extends Control

@onready var hearts = [
	$HBoxContainer/Heart1,
	$HBoxContainer/Heart2,
	$HBoxContainer/Heart3,
	$HBoxContainer/Heart4,
	$HBoxContainer/Heart5
]
@onready var damage_button = $Damage
@onready var heal_button = $Heal

var max_health = 10
var current_health = 10
static var carried_health := -1   # health when the last scene ended; -1 = new game, start full
const RETRY_SCENE := "res://PrefabsAndScenes/Scenes/Floor1.tscn"
const MENU_SCENE := "res://PrefabsAndScenes/Scenes/Main menu.tscn"
var _dead := false

## Called when a new game starts (main menu, retry).
static func new_run() -> void:
	carried_health = -1

const FULL_HEART = preload("res://Assets/Sprites/Hearts/full_heart.png")
const HALF_HEART = preload("res://Assets/Sprites/Hearts/half_heart.png")
const EMPTY_HEART = preload("res://Assets/Sprites/Hearts/empty_heart.png")


func _ready():
	# bullets find this node through the "health_ui" group (see bullet.gd)
	add_to_group("health_ui")
	if carried_health > 0:
		current_health = carried_health
	update_hearts()

	damage_button.pressed.connect(take_damage)
	heal_button.pressed.connect(heal)

func update_hearts():
	for i in range(5):
		var hp = current_health - (i * 2)

		if hp >= 2:
			hearts[i].texture = FULL_HEART
		elif hp == 1:
			hearts[i].texture = HALF_HEART
		else:
			hearts[i].texture = EMPTY_HEART

func take_damage(amount: int = 1) -> void:
	if _dead:
		return
	current_health = max(0, current_health - amount)
	carried_health = current_health
	update_hearts()
	if current_health <= 0:
		_game_over()

## Out of hearts: pause the game and offer Try again / Main menu.
func _game_over() -> void:
	_dead = true
	get_tree().paused = true
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 24)
	layer.add_child(box)
	var title := Label.new()
	title.text = "You fell apart!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	box.add_child(title)
	for b in [["Try again", RETRY_SCENE], ["Main menu", MENU_SCENE]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(360, 80)
		btn.add_theme_font_size_override("font_size", 36)
		btn.pressed.connect(_leave.bind(b[1]))
		box.add_child(btn)
	box.get_child(1).grab_focus()

func _leave(scene: String) -> void:
	get_tree().paused = false
	new_run()
	preload("res://Assets/Scripts/Charmovement.gd").new_run()
	get_tree().change_scene_to_file(scene)

func heal():
	current_health = min(max_health, current_health + 1)
	carried_health = current_health
	update_hearts()


# her frame updatelemeye gerek yok zaten değişince updateliyo
func _process(_delta: float) -> void:
	pass
