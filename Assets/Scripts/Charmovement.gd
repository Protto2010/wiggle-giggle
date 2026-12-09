extends CharacterBody2D
var SPEED = 50
var speed = SPEED * 10
#use speed instead of SPEED :)

func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()
	
	var Head := $CollisionShape2D/AnimatedSprite2D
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
