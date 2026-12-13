extends Area2D
## A door between two rooms (made by isaac_rooms.gd). Walk into it to go to the
## room on the other side. While the room still has enemies it's locked: a red
## bar shows across it and it doesn't let you through. Open doors glow green with
## arrows pointing out, and door_hud.gd shows arrows at the screen edge for them.

var generator: Node          # the isaac_rooms.gd generator
var room                     # the Room this door is in
var normal := Vector2.ZERO   # points out of the room, through the door
var size := Vector2(330, 200)
var locked := false

var _bar: Polygon2D
var _glow: Polygon2D           # green strip across the doorway while it's open
var _arrows: Node2D            # chevrons pointing out through the doorway
const OPEN_COLOR := Color(0.35, 1.0, 0.45)
const LOCKED_COLOR := Color(1.0, 0.25, 0.2)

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
	_glow = Polygon2D.new()
	_glow.polygon = _bar.polygon
	_glow.color = Color(OPEN_COLOR, 0.5)
	_glow.z_index = 2
	add_child(_glow)
	_arrows = Node2D.new()
	_arrows.z_index = 3
	for i in 2:   # two chevrons, ">>", pointing along +x (turned to face out in _process)
		var c := Polygon2D.new()
		c.polygon = PackedVector2Array([Vector2(-30, -70), Vector2(20, 0), Vector2(-30, 70), Vector2(-5, 0)])
		c.position.x = -40.0 + i * 55.0
		c.color = OPEN_COLOR
		_arrows.add_child(c)
	add_child(_arrows)
	add_to_group("door_marker")
	set_locked(locked)
	body_entered.connect(_on_body_entered)

func _process(_delta: float) -> void:
	if locked:
		return
	_arrows.global_rotation = normal.angle()
	var t := Time.get_ticks_msec() / 1000.0
	_arrows.global_position = global_position + normal * (sin(t * 5.0) * 18.0)   # nudges outward
	var a := 0.6 + 0.4 * sin(t * 4.0)
	_arrows.modulate.a = a
	_glow.modulate.a = a

## door_hud.gd: show an edge-of-screen arrow only for doors of the room you're in.
func wants_indicator() -> bool:
	return generator != null and room != null and generator.get("current") == room

func indicator_color() -> Color:
	return LOCKED_COLOR if locked else OPEN_COLOR

func set_locked(value: bool) -> void:
	locked = value
	if _bar:
		_bar.visible = locked
		_glow.visible = not locked
		_arrows.visible = not locked

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and generator:
		generator.use_door.call_deferred(self)
