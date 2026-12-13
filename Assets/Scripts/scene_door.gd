extends Area2D
## Stand on this and press Space (the "split" action) to go to `target_scene`.
## Used for the box in the Start scene and for the exit in each floor's ending room.

@export_file("*.tscn") var target_scene: String = ""
@export var action: StringName = &"split"

var player: Node2D = null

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

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player = body
		body.set("at_door", true)   # stops Space from also throwing the torso

func _on_body_exited(body: Node2D) -> void:
	if body == player:
		body.set("at_door", false)
		player = null

func _process(_delta: float) -> void:
	if player and target_scene != "" and Input.is_action_just_pressed(action):
		set_process(false)
		print("tried entering ", describe(target_scene))
		get_tree().change_scene_to_file.call_deferred(target_scene)
