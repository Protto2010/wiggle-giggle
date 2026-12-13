extends Node2D
## Isaac-style floor generator.
##
## Every room scene is made of floor cells (the Floor sprites, each CELL big).
## Rooms are put on a grid: a room takes as many grid squares as it has cells,
## and two rooms are joined where a cell edge of one faces a cell edge of the
## other. Each join gets a pair of doors; walking into one puts you at the
## other. Rooms are spread far apart in the world (doors teleport), so their
## real sizes never matter.
##
## Entering a room you haven't cleared spawns its enemies and locks its doors
## until they're all dead.
##
## To add a room: make a scene like newroom3 (TileMapLayer + Floor sprites on
## the CELL grid) and add it to ROOM_SCENES. Doorway gaps in its walls are used
## when they're on an edge that gets a door, and closed up otherwise; edges with
## no gap get a doorway cut where needed.

const ROOM_SCENES: Array[PackedScene] = [
	preload("res://PrefabsAndScenes/Scenes/newroom3.tscn"),
	preload("res://PrefabsAndScenes/Scenes/newroom_4.tscn"),
]

@export var max_rooms := 8
@export var floor_number := 1                    # later floors spawn more enemies
## Scene the exit in the farthest room leads to (next floor or the boss fight). Empty = no exit.
@export_file("*.tscn") var exit_scene: String = ""

const CELL := Vector2(1167, 712)       # size of one floor cell in the room scenes
const ROOM_SPACING := 20000.0          # rooms sit this far apart in the world
const DOOR_WIDTH := 330.0
const DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const FLIPS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const WALL_TERRAIN_SET := 0
const WALL_TERRAIN := 0
const TELEPORT_COOLDOWN := 0.4

const SCENE_DOOR := preload("res://PrefabsAndScenes/SceneDoor.tscn")
const SceneDoorScript := preload("res://Assets/Scripts/scene_door.gd")
const RoomDoor := preload("res://Assets/Scripts/room_door.gd")
const EnemySpawner := preload("res://Assets/Scripts/enemyspawner.gd")


class Room:
	var node: Node2D
	var scene: PackedScene
	var flip: Vector2i
	var anchor: Vector2i              # grid square of the room's first cell
	var cells: Array[Vector2i] = []   # grid squares, relative to anchor (flip applied)
	var origin: Vector2               # local position of the first Floor sprite
	var doors: Array = []             # RoomDoor nodes
	var links: Array = []             # Rooms joined to this one
	var spawners: Array[Marker2D] = []
	var visited := false
	var cleared := false
	var alive := 0                    # enemies still alive in this room

	## Free edges: [cell, dir] where the cell has no neighbour of its own.
	func slots() -> Array:
		var out := []
		for c in cells:
			for d in DIRS:
				if not cells.has(c + d):
					out.append([c, d])
		return out


var grid: Dictionary[Vector2i, Room] = {}
var rooms: Array[Room] = []
var start_room: Room
var current: Room
var _cooldown := 0.0
var _cell_cache: Dictionary = {}   # scene -> [origin, unflipped cells]


func _ready() -> void:
	_generate()
	for room in rooms:
		_build_room(room)
	start_room.cleared = true   # the room you start in is safe
	_add_exit()
	_enter_room.call_deferred(start_room, Vector2.INF)
	if owner:
		print("entered ", SceneDoorScript.describe(owner.scene_file_path))


func _process(delta: float) -> void:
	_cooldown -= delta


# ------------------------------------------------------------------ layout

func _template(scene: PackedScene) -> Array:
	if not _cell_cache.has(scene):
		var n: Node2D = scene.instantiate()
		var floors := n.get_children().filter(func(c): return c is Sprite2D and c.name.begins_with("Floor"))
		var origin: Vector2 = floors[0].position
		var cells: Array[Vector2i] = []
		for f: Sprite2D in floors:
			var c := Vector2i(((f.position - origin) / CELL).round())
			if not cells.has(c):
				cells.append(c)
		_cell_cache[scene] = [origin, cells]
		n.free()
	return _cell_cache[scene]


func _make_room(scene: PackedScene, flip: Vector2i) -> Room:
	var t := _template(scene)
	var r := Room.new()
	r.scene = scene
	r.flip = flip
	r.origin = t[0]
	for c: Vector2i in t[1]:
		r.cells.append(c * flip)
	return r


func _fits(r: Room, anchor: Vector2i) -> bool:
	for c in r.cells:
		if grid.has(anchor + c):
			return false
	return true


func _place(r: Room, anchor: Vector2i) -> void:
	r.anchor = anchor
	for c in r.cells:
		grid[anchor + c] = r
	r.node = r.scene.instantiate()
	r.node.scale = Vector2(r.flip)
	# the first cell's centre lands on (index * ROOM_SPACING, 0); the start room's is (0, 0)
	r.node.position = Vector2(rooms.size() * ROOM_SPACING, 0) - Vector2(r.flip) * r.origin
	rooms.append(r)
	add_child(r.node)


func _generate() -> void:
	start_room = _make_room(ROOM_SCENES.pick_random(), FLIPS.pick_random())
	_place(start_room, Vector2i.ZERO)
	var joins := []   # [room_a, slot_a, room_b, slot_b]
	var tried := {}
	var open: Array[Room] = [start_room]
	while not open.is_empty() and rooms.size() < max_rooms:
		var room: Room = open.pick_random()
		var free := room.slots().filter(func(s): return not tried.has([room, s]) and not grid.has(room.anchor + s[0] + s[1]))
		if free.is_empty():
			open.erase(room)
			continue
		var slot: Array = free.pick_random()
		tried[[room, slot]] = true
		var target: Vector2i = room.anchor + slot[0] + slot[1]
		var options := []
		for scene in ROOM_SCENES:
			for flip in FLIPS:
				options.append([scene, flip])
		options.shuffle()
		for opt in options:
			var nr := _make_room(opt[0], opt[1])
			var matches := nr.slots().filter(func(s): return s[1] == -slot[1])
			matches.shuffle()
			var placed := false
			for s in matches:
				var anchor: Vector2i = target - s[0]
				if _fits(nr, anchor):
					_place(nr, anchor)
					joins.append([room, slot, nr, s])
					room.links.append(nr)
					nr.links.append(room)
					open.append(nr)
					placed = true
					break
			if placed:
				break
	_joins = joins   # doors are cut once the rooms are in the tree

var _joins := []


# ------------------------------------------------------------------ geometry of one room

func _tm(r: Room) -> TileMapLayer:
	return r.node.get_node("TileMapLayer")

func _has_tile(r: Room, global_point: Vector2) -> bool:
	var tm := _tm(r)
	return tm.get_cell_source_id(tm.local_to_map(tm.to_local(global_point))) != -1

## The room's walls are one terrain blob: atlas tile FLOOR_TILE of source 0 is
## the walkable inside, every other tile (edges, corners, blocks) is solid, and
## no tile at all is outside / a pit.
const FLOOR_TILE := Vector2i(1, 1)

func _is_floor_cell(tm: TileMapLayer, cell: Vector2i) -> bool:
	return tm.get_cell_source_id(cell) == 0 and tm.get_cell_atlas_coords(cell) == FLOOR_TILE

func _solid(r: Room, global_point: Vector2) -> bool:
	var tm := _tm(r)
	return not _is_floor_cell(tm, tm.local_to_map(tm.to_local(global_point)))

func _tile_size(r: Room) -> float:
	var tm := _tm(r)
	return tm.tile_set.tile_size.x * absf(tm.global_scale.x)

## Global centre of one of the room's cells (cell relative to its anchor, flip applied).
func cell_centre(r: Room, c: Vector2i) -> Vector2:
	return r.node.global_position + Vector2(r.flip) * r.origin + Vector2(c) * CELL


## Looks at the wall on one edge of a cell. Returns {wall, gap_t, gaps} where
## wall = distance from the cell centre to the wall's outer face, gaps = list of
## lateral offsets with no wall, gap_t = middle of the widest gap (or 0).
func _edge(r: Room, c: Vector2i, d: Vector2i) -> Dictionary:
	var ts := _tile_size(r)
	var g := cell_centre(r, c)
	var n := Vector2(d)
	var a := Vector2(absf(n.y), absf(n.x))
	var half_len := (CELL * a).length() / 2.0
	var far := (CELL * n.abs()).length()
	var hits := {}
	var t := -half_len + ts * 0.5
	while t <= half_len - ts * 0.5:
		var s := far
		while s > 0.0 and not _has_tile(r, g + a * t + n * s):
			s -= ts / 4.0
		hits[t] = s
		t += ts / 4.0
	var vals := hits.values().filter(func(v): return v > 0.0)
	if vals.is_empty():
		return {}
	vals.sort()
	var wall: float = vals[vals.size() / 2]
	var gaps := []
	for k in hits:
		if hits[k] < wall - ts * 1.5:
			gaps.append(k)
	# widest run of neighbouring gap samples
	gaps.sort()
	var best := []
	var run := []
	for k in gaps:
		if not run.is_empty() and k - run[-1] > ts / 4.0 + 0.5:
			run = []
		run.append(k)
		if run.size() > best.size():
			best = run.duplicate()
	var gap_t := 0.0
	if best.size() >= 3:
		gap_t = (best[0] + best[-1]) / 2.0
	return {"wall": wall, "gaps": gaps, "gap_t": gap_t, "door": best.size() >= 3}


func _build_room(r: Room) -> void:
	var tm := _tm(r)
	var ts := _tile_size(r)
	var edges := {}
	for s in r.slots():
		var e := _edge(r, s[0], s[1])
		if not e.is_empty():
			edges[s] = e

	# 1. close every gap in the outer walls
	for s in edges:
		var e: Dictionary = edges[s]
		var g := cell_centre(r, s[0])
		var n := Vector2(s[1])
		var a := Vector2(absf(n.y), absf(n.x))
		var cells: Array[Vector2i] = []
		for t in e.gaps:
			for k in [0.5, 1.5]:
				var cell := tm.local_to_map(tm.to_local(g + a * t + n * (e.wall - ts * k)))
				if tm.get_cell_source_id(cell) == -1 and not cells.has(cell):
					cells.append(cell)
		if not cells.is_empty():
			tm.set_cells_terrain_connect(cells, WALL_TERRAIN_SET, WALL_TERRAIN)

	# 2. cut a doorway (and add a door) on each joined edge
	for j in _joins:
		for side in [[j[0], j[1], j[2], j[3]], [j[2], j[3], j[0], j[1]]]:
			if side[0] != r or not edges.has(side[1]):
				continue
			var e: Dictionary = edges[side[1]]
			var door := _cut_door(r, side[1], e)
			door.set_meta("join", [side[2], side[3]])
			door.set_meta("slot", side[1])
			r.doors.append(door)

	# 3. walls you can bump into (the tileset has no collision of its own)
	_add_tile_collision(r)

	# 4. one enemy spawner per cell, somewhere free near the cell's middle
	for c in r.cells:
		var p := free_point(r, cell_centre(r, c), CELL * 0.3)
		if p != Vector2.INF:
			var m := Marker2D.new()
			m.set_script(EnemySpawner)
			m.name = "Enemyspawner"
			r.node.add_child(m)
			m.global_position = p
			r.spawners.append(m)


func _cut_door(r: Room, slot: Array, e: Dictionary) -> Area2D:
	var tm := _tm(r)
	var ts := _tile_size(r)
	var g := cell_centre(r, slot[0])
	var n := Vector2(slot[1])
	var a := Vector2(absf(n.y), absf(n.x))
	var t: float = e.gap_t
	# erase the wall tiles in the doorway (through the wall's thickness)
	var cells: Array[Vector2i] = []
	var w := -DOOR_WIDTH / 2.0
	while w <= DOOR_WIDTH / 2.0:
		var cell := tm.local_to_map(tm.to_local(g + a * (t + w) + n * (e.wall - ts * 0.5)))
		if tm.get_cell_source_id(cell) != -1 and not cells.has(cell):
			cells.append(cell)
		w += ts / 2.0
	tm.set_cells_terrain_connect(cells, WALL_TERRAIN_SET, -1)
	for c in cells:   # anything the terrain pass left behind
		tm.erase_cell(c)

	var door := Area2D.new()
	door.set_script(RoomDoor)
	door.name = "Door"
	door.generator = self
	door.normal = n
	door.size = Vector2(DOOR_WIDTH, ts * 2.0)
	r.node.add_child(door)
	door.global_position = g + a * t + n * (e.wall - ts * 1.25)
	door.global_rotation = n.angle() - PI / 2.0 if absf(n.y) > 0.5 else n.angle() + PI / 2.0
	door.global_scale = Vector2.ONE
	door.room = r
	return door


func _solid_cell(tm: TileMapLayer, c: Vector2i) -> bool:
	return tm.get_cell_source_id(c) != -1 and not _is_floor_cell(tm, c)

func _add_tile_collision(r: Room) -> void:
	var tm := _tm(r)
	var body := StaticBody2D.new()
	body.name = "TileCollision"
	r.node.add_child(body)
	var half := Vector2(tm.tile_set.tile_size) / 2.0
	var used := tm.get_used_rect()
	for y in range(used.position.y, used.end.y):
		var x := used.position.x
		while x < used.end.x:
			if not _solid_cell(tm, Vector2i(x, y)):
				x += 1
				continue
			var start := x
			while x < used.end.x and _solid_cell(tm, Vector2i(x, y)):
				x += 1
			var a := tm.to_global(tm.map_to_local(Vector2i(start, y)) - half)
			var b := tm.to_global(tm.map_to_local(Vector2i(x - 1, y)) + half)
			var rect := Rect2(a, Vector2.ZERO).expand(b)
			var shape := RectangleShape2D.new()
			shape.size = rect.size
			var col := CollisionShape2D.new()
			col.shape = shape
			body.add_child(col)
			col.global_position = rect.get_center()
			col.global_scale = Vector2.ONE
			col.global_rotation = 0.0


## A spot near `centre` with no wall or obstacle within a tile. INF if none found.
func free_point(r: Room, centre: Vector2, spread: Vector2) -> Vector2:
	var ts := _tile_size(r)
	for i in 40:
		var p := centre + Vector2(randf_range(-spread.x, spread.x), randf_range(-spread.y, spread.y)) * (0.0 if i == 0 else 1.0)
		var ok := true
		for o in [Vector2.ZERO, Vector2(ts, 0), Vector2(-ts, 0), Vector2(0, ts), Vector2(0, -ts)]:
			if _solid(r, p + o):
				ok = false
				break
		if ok:
			return p
	return Vector2.INF


## Global rectangle around everything in the room (walls included).
func room_bounds(r: Room) -> Rect2:
	var tm := _tm(r)
	var used := tm.get_used_rect()
	var half := Vector2(tm.tile_set.tile_size) / 2.0
	var a := tm.to_global(tm.map_to_local(used.position) - half)
	var b := tm.to_global(tm.map_to_local(used.end - Vector2i.ONE) + half)
	return Rect2(a, Vector2.ZERO).expand(b)


# ------------------------------------------------------------------ playing

func _add_exit() -> void:
	if exit_scene == "" or rooms.size() < 2:
		return
	var dist := {start_room: 0}
	var queue: Array[Room] = [start_room]
	while not queue.is_empty():
		var room: Room = queue.pop_front()
		for other: Room in room.links:
			if not dist.has(other):
				dist[other] = dist[room] + 1
				queue.append(other)
	var far := rooms.filter(func(r): return r != start_room and dist.has(r))
	far.sort_custom(func(a, b): return dist[a] > dist[b])
	var exit_room: Room = far[0]
	var door := SCENE_DOOR.instantiate()
	door.name = "ExitDoor"
	door.target_scene = exit_scene
	exit_room.node.add_child(door)
	var p := free_point(exit_room, cell_centre(exit_room, exit_room.cells.pick_random()), CELL * 0.25)
	door.global_position = p if p != Vector2.INF else cell_centre(exit_room, Vector2i.ZERO)
	door.global_scale = Vector2.ONE


func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player")


## Called by a RoomDoor when the player walks into it.
func use_door(door: Area2D) -> void:
	if _cooldown > 0.0 or door.locked:
		return
	var join: Array = door.get_meta("join")   # [other room, its slot]
	var other: Room = join[0]
	var target: Area2D = null
	for d in other.doors:
		if d.get_meta("slot") == join[1]:
			target = d
	if target == null:
		return
	_cooldown = TELEPORT_COOLDOWN
	var at: Vector2 = target.global_position - target.normal * _tile_size(other) * 2.5
	_bring_torso(other, at)
	_enter_room(other, at)


## A torso left lying on the floor comes along to the next room. Log bots only
## break from a thrown torso, so without this a room of them would trap you.
func _bring_torso(r: Room, at: Vector2) -> void:
	var torso := get_tree().get_first_node_in_group("torso") as Node2D
	if torso == null or not torso.visible:   # hidden = the player is carrying it
		return
	var p := free_point(r, at - Vector2(0, 160), Vector2(100, 100))
	torso.global_position = p if p != Vector2.INF else at
	torso.set("VELOCITY", Vector2.ZERO)


func _enter_room(r: Room, at: Vector2) -> void:
	current = r
	var player := _player()
	if player:
		if at == Vector2.INF:
			var p := free_point(r, cell_centre(r, Vector2i.ZERO), CELL * 0.3)
			at = p if p != Vector2.INF else cell_centre(r, Vector2i.ZERO)
			# body parts lying on the floor (torso, hands) go around the player in the first room
			var offsets := {"torso": Vector2(260, 0), "lhand": Vector2(-180, -200), "rhand": Vector2(180, -200)}
			for group in offsets:
				var part := get_tree().get_first_node_in_group(group) as Node2D
				if part and part.visible and part.get_parent() == owner:
					var pp := free_point(r, at + offsets[group], Vector2(120, 120))
					part.global_position = pp if pp != Vector2.INF else at + offsets[group]
		player.global_position = at
		if "velocity" in player:
			player.velocity = Vector2.ZERO
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			var b := room_bounds(r)
			cam.limit_enabled = true
			cam.limit_left = int(b.position.x)
			cam.limit_top = int(b.position.y)
			cam.limit_right = int(b.end.x)
			cam.limit_bottom = int(b.end.y)
			cam.reset_smoothing()
	if not r.visited:
		r.visited = true
		if not r.cleared:
			_spawn_enemies(r)
	_update_doors(r)


func _spawn_enemies(r: Room) -> void:
	var x := r.spawners.size()
	if x == 0:
		r.cleared = true
		return
	var player := _player()
	var health := get_tree().get_first_node_in_group("health_ui")
	var missing_hp := 0
	if health:
		missing_hp = int(health.max_health - health.current_health)
	var parts := 1   # the head
	if player:
		parts += int(player.get("has_torso") == true) + int(player.get("hand_amount") if player.get("hand_amount") != null else 0)
	var mult := randf() + (floor_number - 1) * 0.1
	var y := EnemySpawner.enemies_to_spawn(x, floor_number, mult, missing_hp, parts)
	print("room enemies: x=%d floor=%d mult=%.2f missing_hp=%d parts=%d -> y=%d" % [x, floor_number, mult, missing_hp, parts, y])
	var pool := r.spawners.duplicate()
	pool.shuffle()
	for i in y:
		var sp: Marker2D = pool[i % pool.size()]
		var enemy: Node2D = sp.spawn_enemy(self)
		if enemy:
			if i >= pool.size():   # more enemies than spawners: don't stack them exactly
				enemy.global_position += Vector2(randf_range(-120, 120), randf_range(-120, 120))
			r.alive += 1
			enemy.tree_exited.connect(_on_enemy_gone.bind(r))
	r.cleared = r.alive == 0


func _on_enemy_gone(r: Room) -> void:
	if not is_inside_tree():
		return
	r.alive -= 1
	if r.alive <= 0:
		r.cleared = true
		_update_doors(r)


func _update_doors(r: Room) -> void:
	for d in r.doors:
		d.set_locked(not r.cleared)
