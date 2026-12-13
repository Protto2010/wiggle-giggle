extends Node2D

const ROOM_SCENES: Array[PackedScene] = [
	preload("res://Room1.tscn"),
	preload("res://Room2.tscn"),
]
const MAX_ROOMS := 8
# which connector the NEW room needs, for each side of the current room
const OPPOSITE := {"left": "right", "right": "left", "up": "down", "down": "up"}

var placed: Array[Rect2] = []   # areas already taken, to stop overlaps

func _ready() -> void:
	var start: Node2D = ROOM_SCENES.pick_random().instantiate()
	_place(start, Vector2.ZERO)

	var open: Array[Node2D] = [start]   # rooms whose connections we still try to fill
	var count := 1
	while not open.is_empty() and count < MAX_ROOMS:
		var room: Node2D = open.pop_front()
		for side in OPPOSITE:
			if count >= MAX_ROOMS:
				break
			var con := room.get_node_or_null("Roomconnection" + side) as Marker2D
			if con == null:
				continue
			var next := _try_attach(room, con, OPPOSITE[side])
			if next:
				open.append(next)
				count += 1

# Try every room type (in random order) until one fits at this connector.
func _try_attach(room: Node2D, con: Marker2D, needed_side: String) -> Node2D:
	var candidates := ROOM_SCENES.duplicate()
	candidates.shuffle()
	for scene: PackedScene in candidates:
		var next: Node2D = scene.instantiate()
		var other := next.get_node_or_null("Roomconnection" + needed_side) as Marker2D
		if other == null:
			next.free()
			continue
		# line the new room's connector up with the current room's connector
		var pos := room.position + con.position - other.position
		if _overlaps(next, pos):
			next.free()
			continue
		_place(next, pos)
		return next
	return null

func _place(room: Node2D, pos: Vector2) -> void:
	room.position = pos
	add_child(room)
	placed.append(_rect_of(room, pos))

func _overlaps(room: Node2D, pos: Vector2) -> bool:
	var r := _rect_of(room, pos).grow(-2)   # shrink a bit so rooms may touch edges
	for p in placed:
		if p.intersects(r):
			return true
	return false

# A room's area = its Floor sprite's rectangle, moved to `pos`.
func _rect_of(room: Node2D, pos: Vector2) -> Rect2:
	var floor: Sprite2D = room.get_node("Floor")
	var r := floor.transform * floor.get_rect()
	r.position += pos
	return r
