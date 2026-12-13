extends Marker2D

const Shieldbot:=preload("res://PrefabsAndScenes/Shieldbot.tscn")
const Cylinderbot:=preload("res://PrefabsAndScenes/Cylinderbot.tscn")

var additionalEmult:int=0 #change ts with floor
var enemymult:float=randf()+additionalEmult*0.1
var spawned := false

# Called by the room generator when the player walks into this spawner's room.
func spawn() -> void:
	if spawned:
		return
	spawned = true
	# more enemies on later floors: the room generator knows which floor this is
	var generator := get_parent().get_parent()
	if generator and "floor_number" in generator:
		additionalEmult = generator.floor_number - 1
		enemymult = randf() + additionalEmult * 0.1
	var scene: PackedScene = Shieldbot if randi_range(1, 2) == 1 else Cylinderbot
	if enemymult>=0.5:
		var enemy := scene.instantiate() as CharacterBody2D 
		# add it next to the room, not inside it: rooms can be flipped, which would mirror the enemy
		var host := get_parent().get_parent() as Node2D
		if host == null:
			host = get_tree().current_scene
		enemy.position = host.to_local(global_position)
		host.add_child.call_deferred(enemy)
