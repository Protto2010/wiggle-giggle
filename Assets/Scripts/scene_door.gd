extends Area2D
## Stand on this and press Space (the "split" action) to go to `target_scene`.
## Used for the box in the Start scene and for the exit in each floor's ending room.

@export_file("*.tscn") var target_scene: String = ""
@export var action: StringName = &"split"

var player: Node2D = null
const EXIT_COLOR := Color(1.0, 0.82, 0.2)
var _marker: Polygon2D   # bouncing gold arrow above the door
var _prompt: Label       # "SPACE" hint while you stand on it

# Human-readable name for a scene, used in the console messages.
static func describe(scene_path: String) -> String:
	match scene_path.get_file().get_basename():
		"Floor1": return "the first floor"
		"Floor2": return "the second floor"
		"Bossfight": return "the boss fight"
		_: return scene_path.get_file().get_basename()

func _ready() -> void:
	# the two easy-to-miss setup steps: say so instead of silently doing nothing
	if target_scene == "":
		push_warning("%s: door has no Target Scene set in the Inspector" % get_path())
	if not get_children().any(func(c): return c is CollisionShape2D or c is CollisionPolygon2D):
		push_warning("%s: door needs a CollisionShape2D child, or it can't detect the player" % get_path())
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	add_to_group("door_marker")
	_marker = Polygon2D.new()
	_marker.polygon = PackedVector2Array([Vector2(-45, -40), Vector2(45, -40), Vector2(0, 30)])
	_marker.color = EXIT_COLOR
	_marker.z_index = 50
	_marker.top_level = true   # rooms can be mirrored: keep the arrow and text upright
	add_child(_marker)
	_prompt = Label.new()
	_prompt.text = "Press SPACE to go deeper" if target_scene.get_file().begins_with("Floor") or target_scene.get_file().begins_with("Boss") else "Press SPACE"
	_prompt.add_theme_font_size_override("font_size", 42)
	_prompt.add_theme_constant_override("outline_size", 12)
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_color_override("font_color", EXIT_COLOR)
	_prompt.z_index = 50
	_prompt.top_level = true
	_prompt.visible = false
	add_child(_prompt)

## door_hud.gd: show the edge-of-screen arrow while you're in this door's room
## (on floors the door sits in the exit room; the Start scene is one room).
func wants_indicator() -> bool:
	var gen := get_parent().get_parent() if get_parent() else null
	if gen and "current" in gen and gen.current != null:
		return gen.current.node == get_parent()
	return true

func indicator_color() -> Color:
	return EXIT_COLOR

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player = body
		body.set("at_door", true)   # stops Space from also throwing the torso

func _on_body_exited(body: Node2D) -> void:
	if body == player:
		body.set("at_door", false)
		player = null

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_marker.global_position = global_position + Vector2(0, -170 - sin(t * 4.0) * 20.0)
	_prompt.visible = player != null
	_prompt.global_position = global_position + Vector2(-_prompt.size.x / 2.0, 110)
	if player and target_scene != "" and Input.is_action_just_pressed(action):
		set_process(false)
		print("tried entering ", describe(target_scene))
		get_tree().change_scene_to_file.call_deferred(target_scene)
