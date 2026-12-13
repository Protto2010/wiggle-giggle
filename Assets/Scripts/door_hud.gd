extends CanvasLayer
## Screen-edge arrows (autoload "DoorHUD"). Every door in the "door_marker" group
## that is off screen gets an arrow at the edge of the screen pointing at it,
## in the door's colour (green = open, red = locked, gold = way to the next floor).
## A door decides itself whether it wants an arrow (only doors of the room you're in).

const MARGIN := 70.0
const SIZE := 34.0

var _canvas: Control


func _ready() -> void:
	layer = 40   # above the game, below the pause menu (60)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_arrows)
	add_child(_canvas)


func _process(_delta: float) -> void:
	_canvas.queue_redraw()


func _draw_arrows() -> void:
	if get_tree().paused:
		return
	var view := get_viewport().get_visible_rect()
	var to_screen := get_viewport().get_canvas_transform()
	var inner := view.grow(-MARGIN)
	var centre := view.get_center()
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 150.0)
	for door in get_tree().get_nodes_in_group("door_marker"):
		if not door.is_visible_in_tree() or not door.has_method("wants_indicator") or not door.wants_indicator():
			continue
		var p: Vector2 = to_screen * door.global_position
		if view.grow(-20).has_point(p):
			continue   # on screen: the door's own marker is enough
		# where the line from the screen centre to the door leaves the inner rectangle
		var d := p - centre
		var k := minf(absf((inner.size.x / 2.0) / d.x) if d.x != 0.0 else INF, absf((inner.size.y / 2.0) / d.y) if d.y != 0.0 else INF)
		var at := centre + d * k
		var dir := d.normalized()
		var side := dir.orthogonal()
		var col: Color = door.indicator_color()
		col.a *= pulse
		var tip := at + dir * SIZE
		var pts := PackedVector2Array([tip, at - dir * SIZE * 0.6 + side * SIZE, at - dir * SIZE * 0.2, at - dir * SIZE * 0.6 - side * SIZE])
		_canvas.draw_colored_polygon(pts, col)
		pts.append(tip)
		_canvas.draw_polyline(pts, Color(0, 0, 0, 0.8 * pulse), 4.0, true)
