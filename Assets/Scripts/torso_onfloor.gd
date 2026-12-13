extends Area2D
var VELOCITY := Vector2.ZERO
var FRICTION = 1000

const HIT_MIN_SPEED := 300.0   # only hurts while flying, not when lying on the floor

func _ready() -> void:
	body_entered.connect(_on_hit)

func _on_hit(body: Node2D) -> void:
	var enemy := body as Enemy
	if enemy and enemy.hurt_by_torso and VELOCITY.length() >= HIT_MIN_SPEED:
		enemy.hurt(1, VELOCITY.normalized() * 600.0)

func _enter_tree() -> void:
	add_to_group("torso")   # so Char can find it from inside its own scene

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	position += VELOCITY * delta
	VELOCITY = VELOCITY.move_toward(Vector2.ZERO, FRICTION * delta)
			
		
