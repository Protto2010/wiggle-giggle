extends Node2D

const ROOM_SCENES: Array[PackedScene] = [
	preload("res://PrefabsAndScenes/Room1.tscn"),
	preload("res://PrefabsAndScenes/Room2.tscn"),
]
@export var max_rooms := 8
@export var floor_number := 1                    # later floors spawn more enemies
## Scene the exit in the ending room leads to (next floor or the boss fight). Empty = no exit.
@export_file("*.tscn") var exit_scene: String = ""
const SCENE_DOOR := preload("res://PrefabsAndScenes/SceneDoor.tscn")
# which connector the NEW room needs, for each side of the current room
const OPPOSITE := {"left": "right", "right": "left", "up": "down", "down": "up"}

var placed: Array[Rect2] = []   # areas already taken, to stop overlaps
var used: Dictionary[Marker2D, bool] = {}   # connectors that lead into another room
var links: Dictionary[Node2D, Array] = {}   # room -> rooms it connects to
var start_room: Node2D
var exit_room: Node2D

# Rooms can be placed mirrored, so a room with a "down" exit can also be used
# as a room with an "up" exit (flipped vertically), and left <-> right.
const FLIPS: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
const DEAD_END_COLOR := Color(0.07, 0.0, 0.0)   # colour of the caps on unused exits

func _ready() -> void:
	var start: Node2D = ROOM_SCENES.pick_random().instantiate()
	_place(start, Vector2.ZERO)
	start_room = start

	# Grow from a random room that still has free exits, so the layout
	# branches out in several directions instead of making one long corridor.
	var open: Array[Node2D] = [start]
	var count := 1
	while not open.is_empty() and count < max_rooms:
		var room: Node2D = open.pick_random()
		var free_sides := _free_sides(room)
		if free_sides.is_empty():
			open.erase(room)
			continue
		var side: String = free_sides.pick_random()
		var next := _try_attach(room, side)
		if next:
			open.append(next)
			count += 1

	_seal_unused_exits()
	# the room you start in is safe: no enemies
	start.get_node("EnterTrigger").queue_free()
	_add_exit()

# Dead ends are rooms with only one way in. The dead end farthest from the
# start becomes the ending room and gets the exit to the next floor / boss fight.
func _add_exit() -> void:
	if exit_scene == "" or links.size() < 2:
		return
	var dist := {start_room: 0}   # rooms away from the start (breadth-first search)
	var queue: Array[Node2D] = [start_room]
	while not queue.is_empty():
		var room: Node2D = queue.pop_front()
		for other: Node2D in links[room]:
			if not dist.has(other):
				dist[other] = dist[room] + 1
				queue.append(other)
	var dead_ends := links.keys().filter(func(r): return r != start_room and links[r].size() == 1)
	var candidates: Array = dead_ends if not dead_ends.is_empty() else links.keys().filter(func(r): return r != start_room)
	candidates.sort_custom(func(a, b): return dist[a] > dist[b])
	exit_room = candidates[0]

	var door := SCENE_DOOR.instantiate()
	door.name = "ExitDoor"
	door.target_scene = exit_scene
	door.position = _local_rect(exit_room).get_center()
	exit_room.add_child(door)

# The marker for a side, taking the room's flip into account
# (a room flipped horizontally uses its "right" marker as its left exit).
func _connector(room: Node2D, side: String) -> Marker2D:
	var node_side := side
	if room.scale.x < 0 and side in ["left", "right"]:
		node_side = OPPOSITE[side]
	if room.scale.y < 0 and side in ["up", "down"]:
		node_side = OPPOSITE[side]
	return room.get_node_or_null("Roomconnection" + node_side) as Marker2D

# Sides of this room that have an exit not yet tried.
func _free_sides(room: Node2D) -> Array[String]:
	var sides: Array[String] = []
	for side: String in OPPOSITE:
		var con := _connector(room, side)
		if con and not used.has(con) and not con.has_meta("tried"):
			sides.append(side)
	return sides

# Try every room type and flip (in random order) until one fits at this exit.
func _try_attach(room: Node2D, side: String) -> Node2D:
	var con := _connector(room, side)
	con.set_meta("tried", true)   # whether it works or not, don't try this exit again
	var options: Array = []
	for scene in ROOM_SCENES:
		for flip in FLIPS:
			options.append([scene, flip])
	options.shuffle()

	for option in options:
		var next: Node2D = option[0].instantiate()
		next.scale = option[1]
		var other := _connector(next, OPPOSITE[side])
		if other == null:
			next.free()
			continue
		# line the new room's exit up with the current room's exit
		var pos := room.position + con.position * room.scale - other.position * next.scale
		if _overlaps(next, pos):
			next.free()
			continue
		_place(next, pos)
		used[con] = true
		used[other] = true
		links[room].append(next)
		links[next].append(room)
		return next
	return null

# Exits that never got a room behind them would lead into the void: block them.
func _seal_unused_exits() -> void:
	for room in get_children():
		for child in room.get_children():
			if child is Marker2D and child.name.begins_with("Roomconnection") and not used.has(child):
				_add_cap(room, child.position)

func _add_cap(room: Node2D, at: Vector2) -> void:
	const SIZE := Vector2(240, 240)
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	var col := CollisionShape2D.new()
	col.shape = shape
	var look := Polygon2D.new()
	look.color = DEAD_END_COLOR
	look.polygon = PackedVector2Array([-SIZE / 2, Vector2(SIZE.x, -SIZE.y) / 2, SIZE / 2, Vector2(-SIZE.x, SIZE.y) / 2])
	var cap := StaticBody2D.new()
	cap.name = "ExitCap"
	cap.position = at
	cap.add_child(look)
	cap.add_child(col)
	room.add_child(cap)

func _place(room: Node2D, pos: Vector2) -> void:
	room.position = pos
	add_child(room)
	placed.append(_rect_of(room, pos))
	links[room] = []
	_add_enter_trigger(room)

# An invisible area covering the room's floor. When the player walks in,
# every enemy spawner in that room spawns its enemy (only the first time).
const TRIGGER_INSET := 80.0   # keep it inside the walls so standing in a doorway doesn't count

func _add_enter_trigger(room: Node2D) -> void:
	var r := _local_rect(room).grow(-TRIGGER_INSET)   # room-local rectangle
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var col := CollisionShape2D.new()
	col.shape = shape
	col.position = r.get_center()

	var area := Area2D.new()
	area.name = "EnterTrigger"
	area.monitorable = false
	area.add_child(col)
	area.body_entered.connect(_on_room_entered.bind(room, area))
	room.add_child(area)

func _on_room_entered(body: Node2D, room: Node2D, area: Area2D) -> void:
	if not body.is_in_group("player"):
		return
	area.set_deferred("monitoring", false)   # one-shot: the room is now active
	for child in room.get_children():
		if child.has_method("spawn"):
			child.spawn()

func _overlaps(room: Node2D, pos: Vector2) -> bool:
	var r := _rect_of(room, pos).grow(-2)   # shrink a bit so rooms may touch edges
	for p in placed:
		if p.intersects(r):
			return true
	return false

# A room's floor rectangle in the room's own coordinates.
func _local_rect(room: Node2D) -> Rect2:
	var floor_sprite: Sprite2D = room.get_node("Floor")
	return floor_sprite.transform * floor_sprite.get_rect()

# The same rectangle in the generator's coordinates, with the room's flip and `pos`.
func _rect_of(room: Node2D, pos: Vector2) -> Rect2:
	return Transform2D(0.0, room.scale, 0.0, pos) * _local_rect(room)
