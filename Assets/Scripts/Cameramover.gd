extends CharacterBody2D
const ACCEL := 2000.0
const FRICTION := 2000.0
const SPEED = 50
var speed = SPEED * 10
#use speed instead of SPEED :)
@onready var Head: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

func _physics_process(_delta: float) -> void:
	
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction != Vector2.ZERO:
		velocity = velocity.move_toward(direction * speed, ACCEL * _delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * _delta)
		
		
	move_and_slide()
