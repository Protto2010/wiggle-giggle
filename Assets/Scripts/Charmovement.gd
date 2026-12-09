
extends CharacterBody2D
const ACCEL := 6000.0
const FRICTION := 2000.0
const SPEED = 50
var speed = SPEED * 10

@onready var Head: AnimatedSprite2D = $AnimatedSprite2D
#use speed instead of SPEED :)

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

func _animator() -> void:
	if Input.is_action_pressed("move_left"):
		Head.play("Wiggle-Left")
	elif Input.is_action_pressed("move_right"):
		Head.play("Wiggle-Right")
	elif Input.is_action_pressed("move_down"):
		Head.play("Wiggle-Down")
	elif Input.is_action_pressed("move_up"):
		Head.play("Wiggle-Up")
	else:
		Head.play("Wiggle-Idle")

func _physics_process(_delta: float) -> void:
	
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction != Vector2.ZERO:
		velocity = velocity.move_toward(direction * speed, ACCEL * _delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * _delta)
		
		
	move_and_slide()
	_animator()
	
	
