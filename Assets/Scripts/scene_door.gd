extends Area2D
## Stand on this and press Space (the "split" action) to go to `target_scene`.
## Used for the box in the Start scene and for the exit in each floor's ending room.

@export_file("*.tscn") var target_scene: String = ""
@export var action: StringName = &"split"

var player: Node2D = null

func _ready() -> void:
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
		get_tree().change_scene_to_file.call_deferred(target_scene)
