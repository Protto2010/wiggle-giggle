extends CharacterBody2D
var ACCEL := 6000
var FRICTION = 700
var SPEED = 500
var TURN_ACCEL := 1000
var split_time = 1.5
#use speed instead of SPEED :)
@onready var Head: AnimatedSprite2D = $AnimatedSprite2D
@onready var mChar: CharacterBody2D = $"../Char"
#phase1 Keep distance from player
#phase2 stand still(0.5s) and fire bullet
#phase3 deploy a shield that hurts the player when interacted(2s)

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
const delay: float = 0.2
var timer: float = delay/2
var pos: Vector2 
var random: float = randf_range(TAU/-2,TAU/2) #define a random angle
var stage: int = 1
func _physics_process(_delta: float) -> void:
	
	var Charpos: Vector2 = mChar.global_position #the main characters 2d vectoral position
	var distance: Vector2 = Charpos-global_position #vectoral position of
	var previousrandom: float = random
	random=randf_range(TAU/-6,TAU/6) + previousrandom #define a random angle
	var radius: float = distance.length() #sqrt((abs(distance.x*distance.x+distance.y))) -- findig the amount of the distance
	timer-=_delta
	if timer <= 0:
		timer = delay
		pos = Charpos + Vector2(cos(random), sin(random)) * (radius+randf_range(600,700))
	if radius < 600 and stage==1: #dont forget the phases
		var direction := ((pos-global_position).normalized())
		var accel := ACCEL
		if split_time>0 and direction.dot(velocity.normalized()) < 0.9:
			accel=TURN_ACCEL
		velocity = velocity.move_toward(direction * SPEED, accel * _delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * _delta)
	
	move_and_slide()
	_animator()
