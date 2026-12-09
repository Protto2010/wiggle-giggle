extends CharacterBody2D 

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

const SPEED = 300.0
	

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING


func _physics_process(_delta: float) -> void:
	var float directionaldeceleration = 0
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction == Vector2(0,-1):
		
	if direction == Vector2(0,1):
		
	if direction == Vector2(-1,0):
		
	if direction == Vector2(1,0):
		
	velocity = direction * SPEED
	if direction != Vector2(0, 0):
		print('a')
	move_and_slide()
