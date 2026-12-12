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

const FULL_HEART = preload("res://Assets/Sprites/Hearts/full_heart.png")
const HALF_HEART = preload("res://Assets/Sprites/Hearts/half_heart.png")
const EMPTY_HEART = preload("res://Assets/Sprites/Hearts/empty_heart.png")


func _ready():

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


func take_damage():
	current_health = max(0, current_health - 1)
	update_hearts()

func heal():
	current_health = min(max_health, current_health + 1)
	update_hearts()


# her frame updatelemeye gerek yok zaten değişince updateliyo
func _process(_delta: float) -> void:
	pass
