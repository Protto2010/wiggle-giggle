extends CharacterBody2D
func become_head():
	Head.sprite_frames = headstate
	DEFAULTSPEED = 500
	SPEED = DEFAULTSPEED
	ACCEL = 6000
	Head.scale = Vector2(0.3, 0.3)

# var army
var ACCEL := 6000
var FRICTION = 700
var SPEED = 500
var TURN_ACCEL := 1000
var split_time = 1.5
var DEFAULTSPEED= SPEED
var Torsoheadstate = preload("res://Assets/Animations/Torsoheadstate.tres")
var headstate = preload("res://Assets/Animations/Wiggle-idle.tres")
var Pinstate = preload("res://Assets/Animations/Pin.tres")
var has_torso= false
var is_pin = false
var THROW_SPEED= 2000
var cantpickup = 0
var boost_time = 0
const ANIM_MIN_SCALE := 0.5
const ANIM_MAX_SCALE := 4.0
var throwing:bool=false
var hand_amount = 0
var pin_accel = 300

@onready var Head: AnimatedSprite2D = $"AnimatedSprite2D"
@onready var Torsohead: Area2D = $"../Torsoonfloor"
@onready var Lhand: Area2D = $"../Lhand"
@onready var Rhand: Area2D = $"../Rhand"

func _ready() -> void:
	become_head()
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	


func _animator() -> void:
	if has_torso == true and not is_pin:
		Head.play("Wiggle-Idle")
		return
	var move_speed := velocity.length()
	if move_speed < 20.0:
		Head.speed_scale = 1.0
		Head.play("Wiggle-Idle")
		return
		
	#Demir did this I think its for setting anim speed depending on velocity (hella tuff)
	Head.speed_scale = clampf(move_speed / SPEED, ANIM_MIN_SCALE, ANIM_MAX_SCALE)
	if absf(velocity.x) > absf(velocity.y):
		Head.play("Wiggle-Right" if velocity.x > 0.0 else "Wiggle-Left")
	else:
		Head.play("Wiggle-Down" if velocity.y > 0.0 else "Wiggle-Up")
		

func _physics_process(delta: float) -> void:
	#Basic movement
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")


	if direction != Vector2.ZERO:
			var accel := ACCEL
			if split_time>0 and direction.dot(velocity.normalized()) < 0.9:
				accel=TURN_ACCEL
			velocity = velocity.move_toward(direction * SPEED, accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)

	#Pin mode drains its max speed by pin_accel per second, at 0 it is forced to split since it cant move
	if is_pin:
		SPEED = move_toward(SPEED, 0, pin_accel * delta)
		if SPEED <= 0:
			force_split(direction)

	#Boost from split  (for head)
	if Input.is_action_pressed("split") and boost_time <= 0 and not has_torso:
		split_time= 1.5
		SPEED = 900
		ACCEL = 15000

	#return to regular speed after split boost (for head)
	if Input.is_action_just_released("split") and boost_time <= 0 and not has_torso:
		SPEED = DEFAULTSPEED
		ACCEL = 6000


	if Input.is_action_just_released("split"):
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
	if throwing==false:
		_animator()
	

#BECOMING THINGS FUNCS
func become_torsohead():
	Head.sprite_frames = Torsoheadstate
	DEFAULTSPEED = 400
	SPEED = DEFAULTSPEED
	ACCEL = 15000
	Head.scale = Vector2(0.6,0.6)
	has_torso = true
	
func become_pin():
	Head.sprite_frames = Pinstate
	DEFAULTSPEED = 900
	SPEED = DEFAULTSPEED * 2.5
	ACCEL = 4000
	is_pin = true
	Head.scale = Vector2(0.75,0.75)
	
	
#checks if pin state is reached / should run after every pickup thingy
func check_pin():
	if has_torso == true and hand_amount == 2:
		become_pin()
	
#pickup for torso
func _on_torsoonfloor_body_entered(body: Node2D) -> void:
	if cantpickup > 0:
		return
	become_torsohead()
	Torsohead.visible = false
	Torsohead.monitoring = false
	check_pin()
	
#torso THROW IS HERE !  !  ! ! ! ! ! ! ! ! !  ! !
func throw_torso(direction):
	
	Torsohead.global_position = Head.global_position
	Torsohead.VELOCITY = direction * THROW_SPEED
	Torsohead.visible = true
	has_torso = false
	is_pin = false
	become_head()
	throwing=true
	Head.play("Throw-Torso")
	SPEED = 1200
	ACCEL = 15000
	boost_time = 1.6
	cantpickup = 0.2
	Torsohead.monitoring = true
	get_tree().create_timer(0.5).timeout.connect(func(): throwing = false)
		
		
#velocity = velocity.move_toward(direction * SPEED, accel * delta)

#pin ran out of speed: forced split
#for now this just throws the torso, swap in pin's own split ability here later
func force_split(direction):
	throw_torso(direction)

#hand pickup
func _on_lhand_body_entered(body: Node2D) -> void:
	if body != self:
		return 
	hand_amount += 1
	Lhand.visible = false
	Lhand.monitoring = false
	print(hand_amount)
	check_pin()
#hand pickup
func _on_rhand_body_entered(body: Node2D) -> void:
	if body != self:
		return 
	hand_amount += 1
	Rhand.visible = false
	Rhand.monitoring = false
	print(hand_amount)
	check_pin()
