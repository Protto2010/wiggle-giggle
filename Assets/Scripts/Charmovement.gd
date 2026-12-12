extends CharacterBody2D
func become_head():
	Head.sprite_frames = headstate
	DEFAULTSPEED = 500
	SPEED = DEFAULTSPEED
	ACCEL = 6000
	Head.scale = Vector2(0.213, 0.213)


var ACCEL := 6000
var FRICTION = 700
var SPEED = 500
var TURN_ACCEL := 1000
var split_time = 1.5
var DEFAULTSPEED= SPEED
var Torsoheadstate = preload("res://Assets/Animations/Torsoheadstate.tres")
var headstate = preload("res://Assets/Animations/Wiggle-idle.tres")
var has_torso= false
var THROW_SPEED= 2000
var cantpickup = 0
var boost_time = 0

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

func _physics_process(delta: float) -> void:

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	if direction != Vector2.ZERO:
		var accel := ACCEL
		if split_time>0 and direction.dot(velocity.normalized()) < 0.9:
			accel=TURN_ACCEL
		velocity = velocity.move_toward(direction * SPEED, accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	if Input.is_action_pressed("split") and boost_time <= 0 and not has_torso:
		split_time= 1.5
		SPEED = 900
		ACCEL = 15000
	if Input.is_action_just_released("split") and boost_time <= 0 and not has_torso:
		SPEED = DEFAULTSPEED
		ACCEL = 6000
	if Input.is_action_just_pressed("split"):
		if has_torso == true:
			throw_torso(direction)
	else:
		split_time= split_time-delta
	
	cantpickup = cantpickup - delta
	if boost_time > 0:
		boost_time = boost_time - delta
		if boost_time <= 0:
			SPEED = DEFAULTSPEED
			ACCEL = 6000


	move_and_slide()
	_animator()
	

#Torsohead STATS
func become_torsohead():
	Head.sprite_frames = Torsoheadstate
	DEFAULTSPEED = 400
	SPEED = DEFAULTSPEED
	ACCEL = 15000
	Head.scale = Vector2(0.45,0.45)
	has_torso = true
func _on_torsoonfloor_body_entered(body: Node2D) -> void:
	if cantpickup > 0:
		return
	become_torsohead()
	Torsohead.visible = false
	Torsohead.monitoring = false
	
	
#THROW IS HERE !  !  ! ! ! ! ! ! ! ! !  ! !
func throw_torso(direction):
	Torsohead.global_position = Head.global_position
	Torsohead.VELOCITY = direction * THROW_SPEED
	Torsohead.visible = true
	has_torso = false
	become_head()
	SPEED = 1200
	ACCEL = 15000
	boost_time = 1.6
	cantpickup = 0.5
	Torsohead.monitoring = true
	
		
		
#velocity = velocity.move_toward(direction * SPEED, accel * delta)
		
