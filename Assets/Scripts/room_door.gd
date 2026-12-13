extends Area2D
## A door between two rooms (made by isaac_rooms.gd). Walk into it to go to the
## room on the other side. While the room still has enemies it's locked: a red
## bar shows across it and it doesn't let you through.

var generator: Node          # the isaac_rooms.gd generator
var room                     # the Room this door is in
var normal := Vector2.ZERO   # points out of the room, through the door
var size := Vector2(330, 200)
var locked := false

var _bar: Polygon2D

func _ready() -> void:
	monitorable = false
	var shape := RectangleShape2D.new()
	shape.size = size
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	# no art yet: a plain bar across the doorway while it's locked
	_bar = Polygon2D.new()
	var h := Vector2(size.x / 2.0, size.y / 4.0)
	_bar.polygon = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	_bar.color = Color(0.75, 0.15, 0.1, 0.9)
	_bar.z_index = 2
	add_child(_bar)
	set_locked(locked)
	body_entered.connect(_on_body_entered)

func set_locked(value: bool) -> void:
	locked = value
	if _bar:
		_bar.visible = locked

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and generator:
		generator.use_door.call_deferred(self)
