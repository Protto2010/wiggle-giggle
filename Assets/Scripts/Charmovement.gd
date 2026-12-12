extends CharacterBody2D
var ACCEL := 6000
var FRICTION = 700
var SPEED = 500
var TURN_ACCEL := 1000
var split_time = 1.5
var main_body = Head
var DEFAULTSPEED= SPEED
var Torsoheadstate = preload("res://Assets/Animations/Torsoheadstate.tres")
var headstate = preload("res://Assets/Animations/Wiggle-idle.tres")
var has_torso= false


@onready var Head: AnimatedSprite2D = $"AnimatedSprite2D"
@onready var Torsohead: Area2D = $"../Torsoonfloor"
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
		var accel := ACCEL
		if split_time>0 and direction.dot(velocity.normalized()) < 0.9:
			accel=TURN_ACCEL
		velocity = velocity.move_toward(direction * SPEED, accel * _delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * _delta)
	if Input.is_action_pressed("split"):
		split_time= 1.5
		SPEED = 900
		ACCEL = 15000
	if Input.is_action_just_released("split"):
		SPEED = DEFAULTSPEED
		ACCEL = 6000
	else:
		split_time= split_time-_delta

	move_and_slide()
	_animator()
	

#Torsohead
func become_torsohead():
	Head.sprite_frames = Torsoheadstate
	DEFAULTSPEED = 100
	SPEED = DEFAULTSPEED
	ACCEL = 15000
	Head.scale = Vector2(0.45,0.45)
func _on_torsoonfloor_body_entered(body: Node2D) -> void:
	become_torsohead()
	Torsohead.visible = false
	Torsohead.monitoring = false
