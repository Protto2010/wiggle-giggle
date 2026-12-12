extends Marker2D

const Shieldbot:=preload("res://Shieldbot.tscn")
const Cylinderbot:=preload("res://Cylinderbot.tscn")
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var scene: PackedScene = Shieldbot if randi_range(1, 2) == 1 else Cylinderbot
	var enemy := scene.instantiate() as CharacterBody2D 
	enemy.global_position = global_position
	add_sibling.call_deferred(enemy)
