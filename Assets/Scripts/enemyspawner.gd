extends Marker2D

const Shieldbot:=preload("res://Shieldbot.tscn")
const Cylinderbot:=preload("res://Cylinderbot.tscn")

var additionalEmult:int=0 #change ts with floor
var enemymult:float=randf()+additionalEmult*0.1
func _ready() -> void:
	var scene: PackedScene = Shieldbot if randi_range(1, 2) == 1 else Cylinderbot
	if enemymult>=0.5:
		var enemy := scene.instantiate() as CharacterBody2D 
		enemy.global_position = global_position
		add_sibling.call_deferred(enemy)
