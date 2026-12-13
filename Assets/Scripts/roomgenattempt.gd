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
const SceneDoorScript := preload("res://Assets/Scripts/scene_door.gd")
# which connector the NEW room needs, for each side of the current room
const OPPOSITE := {"left": "right", "right": "left", "up": "down", "down": "up"}

var placed: Array[Rect2] = []   # areas already taken, to stop overlaps
var used: Dictionary[Marker2D, bool] = {}   # connectors that lead into another room
var links: Dictionary[Node2D, Array] = {}   # room -> rooms it connects to
var start_room: Node2D
var connections: Array = []   # [room_a, marker_a, room_b, marker_b] for every doorway used
var exit_room: Node2D

# Rooms can be placed mirrored, so a room with a "down" exit can also be used
# as a room with an "up" exit (flipped vertically), and left <-> right.
const FLIPS: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
const WALL_TERRAIN_SET := 0   # terrain set/terrain of the wavy wall tiles in wall_terrain.tres
const WALL_TERRAIN := 0
const CORRIDOR_WALL := 40.0   # thickness of the invisible side walls of a corridor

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
	_build_corridors()
	# the room you start in is safe: no enemies
	start.get_node("EnterTrigger").queue_free()
	_add_exit()
	# owner = the floor scene this generator sits in (Floor1, Floor2, Bossfight)
	if owner:
		print("entered ", SceneDoorScript.describe(owner.scene_file_path))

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
		connections.append([room, con, next, other])
		links[room].append(next)
		links[next].append(room)
		return next
	return null

# The wall tiles of a room have a one-tile gap at every doorway (with small wall
# stubs on both sides). These are the empty tile cells of that gap, found around
# the connector marker: empty cells with wall tiles on both sides of them.
func _gap_cells(room: Node2D, marker: Marker2D) -> Array[Vector2i]:
	var tm: TileMapLayer = room.get_node("TileMapLayer")
	var center := tm.local_to_map(tm.to_local(marker.global_position))
	var cells: Array[Vector2i] = []
	for offset in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var c: Vector2i = center + offset
		if tm.get_cell_source_id(c) != -1:
			continue
		var walls := func(a: Vector2i, b: Vector2i) -> bool:
			return tm.get_cell_source_id(c + a) != -1 and tm.get_cell_source_id(c + b) != -1
		if walls.call(Vector2i.UP, Vector2i.DOWN) or walls.call(Vector2i.LEFT, Vector2i.RIGHT):
			cells.append(c)
	return cells

# Rectangle covering some tile cells, in the generator's coordinates.
func _cells_rect(room: Node2D, cells: Array[Vector2i]) -> Rect2:
	var tm: TileMapLayer = room.get_node("TileMapLayer")
	var half := Vector2(tm.tile_set.tile_size) / 2.0
	var r := Rect2()
	var first := true
	for c in cells:
		var mid := tm.map_to_local(c)
		for corner in [mid - half, mid + half]:
			var p := to_local(tm.to_global(corner))
			r = Rect2(p, Vector2.ZERO) if first else r.expand(p)
			first = false
	return r

# Exits that never got a room behind them would lead into the void: close the
# gap with the same wavy wall tiles (autotiled, so they join the wall around them)
# and an invisible wall behind them.
func _seal_unused_exits() -> void:
	for room: Node2D in links:
		for child in room.get_children():
			if child is Marker2D and child.name.begins_with("Roomconnection") and not used.has(child):
				_cap_exit(room, child)

func _cap_exit(room: Node2D, marker: Marker2D) -> void:
	var cells := _gap_cells(room, marker)
	if cells.is_empty():
		return
	var tm: TileMapLayer = room.get_node("TileMapLayer")
	tm.set_cells_terrain_connect(cells, WALL_TERRAIN_SET, WALL_TERRAIN)
	_add_wall(_cells_rect(room, cells), "ExitCap")

# A doorway between two rooms: a strip of floor across the gap so it isn't
# black void, and invisible walls along its sides so you can't walk out of it.
func _build_corridors() -> void:
	for link in connections:
		var a_cells := _gap_cells(link[0], link[1])
		var b_cells := _gap_cells(link[2], link[3])
		if a_cells.is_empty() or b_cells.is_empty():
			continue
		var r := _cells_rect(link[0], a_cells).merge(_cells_rect(link[2], b_cells))
		var horizontal := r.size.x >= r.size.y   # which way you walk through it
		_add_corridor_floor(link[0], r)
		if horizontal:
			_add_wall(Rect2(r.position.x, r.position.y - CORRIDOR_WALL, r.size.x, CORRIDOR_WALL), "CorridorWall")
			_add_wall(Rect2(r.position.x, r.end.y, r.size.x, CORRIDOR_WALL), "CorridorWall")
		else:
			_add_wall(Rect2(r.position.x - CORRIDOR_WALL, r.position.y, CORRIDOR_WALL, r.size.y), "CorridorWall")
			_add_wall(Rect2(r.end.x, r.position.y, CORRIDOR_WALL, r.size.y), "CorridorWall")

# Same look as the room's floor (texture, tint, tile size), stretched over `r`.
func _add_corridor_floor(room: Node2D, r: Rect2) -> void:
	var room_floor: Sprite2D = room.get_node("Floor")
	var strip := Sprite2D.new()
	strip.name = "CorridorFloor"
	strip.texture = room_floor.texture
	strip.modulate = room_floor.modulate
	strip.texture_repeat = room_floor.texture_repeat
	strip.z_index = room_floor.z_index
	strip.centered = false
	var s := room_floor.scale.abs()
	strip.scale = s
	strip.region_enabled = true
	strip.region_rect = Rect2(Vector2.ZERO, r.size / s)
	strip.position = r.position
	add_child(strip)

# An invisible wall (StaticBody2D) covering `r`, in the generator's coordinates.
func _add_wall(r: Rect2, wall_name: String) -> void:
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var col := CollisionShape2D.new()
	col.shape = shape
	var wall := StaticBody2D.new()
	wall.name = wall_name
	wall.position = r.get_center()
	wall.add_child(col)
	add_child(wall)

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
