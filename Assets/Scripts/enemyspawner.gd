extends Marker2D
## An enemy spawn point. The room decides how many enemies come out
## (enemies_to_spawn below) and asks spawners to make them.

const Shieldbot := preload("res://PrefabsAndScenes/Shieldbot.tscn")
const Cylinderbot := preload("res://PrefabsAndScenes/Cylinderbot.tscn")
const ENEMIES: Array[PackedScene] = [Shieldbot, Cylinderbot]   # Spiderbot is boss-only

## The spawn equation from the whiteboard:
##   y = (1 + EnemySpawnMult) * (x - (x - FloorNo)) + MissingPlayerHP / (6 - BodyPartsOwned)
## x = number of enemy spawners in the room, y = enemies to spawn (rounded).
## Note x - (x - FloorNo) is just FloorNo, so x cancels out as written.
## MissingPlayerHP is in half hearts. 6 - BodyPartsOwned is kept at least 1 so
## owning every part can't divide by zero.
static func enemies_to_spawn(x: int, floor_no: int, enemy_spawn_mult: float, missing_hp: int, body_parts_owned: int) -> int:
	var y := (1.0 + enemy_spawn_mult) * (x - (x - floor_no)) + float(missing_hp) / maxf(1.0, 6.0 - body_parts_owned)
	return maxi(0, roundi(y))

## Spawns one random enemy here, as a child of `host`. Returns it.
func spawn_enemy(host: Node) -> Node2D:
	var enemy := ENEMIES.pick_random().instantiate() as Node2D
	host.add_child(enemy)
	enemy.global_position = global_position
	return enemy

## Old rooms call spawn() on their spawners: still works, one enemy each.
func spawn() -> void:
	var host: Node = get_parent().get_parent()
	if host == null:
		host = get_tree().current_scene
	spawn_enemy.call_deferred(host)
