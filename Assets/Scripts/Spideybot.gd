extends CharacterBody2D
var ACCEL := 8000
var FRICTION = 700
var SPEED = 100
var speed = 10*SPEED
var TURN_ACCEL := 1000
var health:int=8
#----------------#
const delay: float = 0.2
var timer: float = delay/2
var pos: Vector2 
var random: float = randf_range(TAU/-2,TAU/2) #define a random angle
var stage: int = 1
var phasechange: float = 15
const BRAKE := 6000.0
const SPRINT_SPEED := 2500.0
#----------------#
@onready var SpiderSprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var mChar: CharacterBody2D = get_tree().get_first_node_in_group("player")
#phase1 Keep distance from player
#phase2 stand still(0.5s) and fire bullet
#phase3 deploy a shield that hurts the player when interacted(2s)

func _ready() -> void:
	add_to_group("enemy")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

# animation playback speed follows movement speed:
# moving at `speed` (normal walk) = 1x, slower = slower, sprinting = faster,
# clamped so it never crawls or blurs into a flicker
const ANIM_MIN_SCALE := 0.5
const ANIM_MAX_SCALE := 2.0

# Plays `anim` if this sprite has it, otherwise keeps playing its own animation
# (the bots only have one animation each, e.g. "walk" or "default").
func _play(anim: StringName) -> void:
	SpiderSprite.play(anim if SpiderSprite.sprite_frames.has_animation(anim) else SpiderSprite.animation)

func _animator() -> void:
	var move_speed := velocity.length()
	if move_speed < 20.0:
		SpiderSprite.speed_scale = 1.0
		_play("Wiggle-Idle")
		return
	SpiderSprite.speed_scale = clampf(move_speed / speed, ANIM_MIN_SCALE, ANIM_MAX_SCALE)
	if absf(velocity.x) > absf(velocity.y):
		_play("Wiggle-Right" if velocity.x > 0.0 else "Wiggle-Left")
	else:
		_play("Wiggle-Down" if velocity.y > 0.0 else "Wiggle-Up")
		
func _shoot(target: Vector2) -> void:
	var bullet := Area2D.new()
	bullet.set_script(preload("res://Assets/Scripts/bullet.gd"))
	bullet.name = "bullet"

	var shape := CircleShape2D.new()
	shape.radius = 32.0
	var col := CollisionShape2D.new()
	col.shape = shape
	bullet.add_child(col)

	var sprite := Sprite2D.new()
	sprite.texture = preload("res://Assets/Sprites/Enemy/circle.svg")
	bullet.add_child(sprite)

	get_parent().add_child(bullet)                       # not add_child(): it would follow the enemy
	bullet.global_position = global_position + Vector2(10, 30)
	bullet.velocity = (target - bullet.global_position).normalized() * speed

func _physics_process(delta: float) -> void:
	if not is_instance_valid(mChar):
		return
	#----------------#
	var Charpos: Vector2 = mChar.global_position #the main characters 2d vectoral position
	var distance: Vector2 = Charpos-global_position #vectoral position of
	var previousrandom: float = random
	var radius: float = distance.length() #sqrt((abs(distance.x*distance.x+distance.y))) -- findig the amount of the distance
	#----------------#
	random=randf_range(TAU/-6,TAU/6) + previousrandom #define a random angle
	timer-=delta
	phasechange-=delta
	#----------------#
	if phasechange <= 0:
		#----------------#
		if stage==1:
			stage=2
			phasechange=0.9
		else:
			stage=1
			_shoot(Charpos)
			phasechange=randf_range(2,5)
		#----------------#
		
	if timer <= 0:
		timer = delay
		var away_angle: float = (global_position-Charpos).angle()
		pos = Charpos + Vector2.from_angle(away_angle + randf_range(-PI/3,PI/3)) * randf_range(650,850)

	#----------------#
	if radius < 850 and stage==1: #dont forget the phases
		var direction := ((pos-global_position).normalized())
		var accel := ACCEL
		if direction.dot(velocity.normalized()) < 0.9:
			accel=TURN_ACCEL
		velocity = velocity.move_toward(direction * speed, accel * delta)
		if velocity.length() > speed:
			velocity = velocity.move_toward(velocity.normalized() * speed, BRAKE * delta)
	elif radius>1000 and stage==1:
		var direction := ((Charpos-global_position).normalized())
		velocity = velocity.move_toward(direction * SPRINT_SPEED, ACCEL * 2 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, BRAKE * delta)
	move_and_slide()
	_animator()

func hurtsp()->void:
	if health>0:
		health-=1
	else:
		queue_free()
