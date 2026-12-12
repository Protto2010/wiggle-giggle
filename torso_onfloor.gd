extends Area2D
var VELOCITY := Vector2.ZERO
var FRICTION = 1000

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	position += VELOCITY * delta
	VELOCITY = VELOCITY.move_toward(Vector2.ZERO, FRICTION * delta)
			
		
