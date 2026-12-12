class_name EnemyShield
extends Area2D
# A shield bubble around an enemy. Shieldbot.gd creates it in code (see _make_shield),
# so it doesn't need to be added in the editor.
# `self` = this shield. `body` (in _on_body_entered) = whatever touched it, e.g. Char.

var radius: float = 60.0

func _ready() -> void:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	var sprite := Sprite2D.new()
	sprite.texture = preload("res://Assets/Sprites/Enemy/circle.svg")
	sprite.scale = Vector2.ONE * (radius * 2.0) / sprite.texture.get_width()
	sprite.modulate = Color(0.4, 0.8, 1.0, 0.45)  # see-through blue bubble
	sprite.z_index = 2
	add_child(sprite)

	body_entered.connect(_on_body_entered)
	deactivate()  # starts hidden and harmless

# turn the shield on for `duration` seconds, then off again
func activate(duration: float = 2.0) -> void:
	visible = true
	set_deferred("monitoring", true)
	get_tree().create_timer(duration).timeout.connect(deactivate)

func deactivate() -> void:
	visible = false
	set_deferred("monitoring", false)

func _on_body_entered(body: Node2D) -> void:
	print("shield touched: ", body.name)
	if body.name == "Char":
		get_tree().call_group("health_ui", "take_damage", 1)
