extends Area2D

var velocity := Vector2.ZERO
func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# delete after 5 seconds so bullets don't pile up
	get_tree().create_timer(5.0).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	position += velocity * delta

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		get_tree().call_group("health_ui", "take_damage", 1)
		queue_free()
	elif body is StaticBody2D:   # walls stop bullets
		queue_free()
