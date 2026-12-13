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
const ANIM_MIN_SCALE := 0.5
const BUMP_MIN_SPEED := 300.0   # how fast you must run into an enemy for the bump to hurt it
const BUMP_KNOCKBACK := 900.0
const BUMP_REARM_TIME := 0.15   # must be apart this long before touching the same enemy counts as a new bump
var _last_touch: Dictionary[Node, float] = {}   # enemy -> last time we were touching it
const ANIM_MAX_SCALE := 4.0
var throwing:bool=false
var arrive_grace := 0.25              # ignore Space right after a scene change (the press that used the door)
var at_door := false                # set by SceneDoor: Space goes through the door instead of throwing
static var carried_torso := false   # remembers the torso when the scene changes (Start -> Floor1 -> ...)
@onready var Head: AnimatedSprite2D = $"AnimatedSprite2D"
@onready var Torsohead: Area2D = get_tree().get_first_node_in_group("torso")
func _ready() -> void:
	add_to_group("player")
	# Char is its own scene now, so the pickup signal is connected here instead of in Start.tscn
	if Torsohead and not Torsohead.body_entered.is_connected(_on_torsoonfloor_body_entered):
		Torsohead.body_entered.connect(_on_torsoonfloor_body_entered)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if carried_torso and Torsohead:
		become_torsohead()
		Torsohead.visible = false
		Torsohead.set_deferred("monitoring", false)

# Running into an enemy hurts it (only enemies with hurt_by_bump, so not Cylinderbot).
func _bump_enemies(run_velocity: Vector2) -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var enemy := hit.get_collider() as Enemy
		if enemy == null or not enemy.hurt_by_bump:
			continue
		var now := Time.get_ticks_msec() / 1000.0
		var new_contact: bool = now - _last_touch.get(enemy, -1000.0) > BUMP_REARM_TIME
		_last_touch[enemy] = now   # pushing against it keeps this fresh, so holding still against it doesn't count
		var impact := run_velocity.dot(-hit.get_normal())   # speed going INTO the enemy
		if new_contact and impact >= BUMP_MIN_SPEED:
			enemy.hurt(1, -hit.get_normal() * BUMP_KNOCKBACK)

func _exit_tree() -> void:
	carried_torso = has_torso

func _animator() -> void:
	if has_torso == true:
		Head.play("Wiggle-Idle")   # the torso-head only has this animation
		return
	var move_speed := velocity.length()
	if move_speed < 20.0:
		Head.speed_scale = 1.0
		Head.play("Wiggle-Idle")
		return
	Head.speed_scale = clampf(move_speed / SPEED, ANIM_MIN_SCALE, ANIM_MAX_SCALE)
	if absf(velocity.x) > absf(velocity.y):
		Head.play("Wiggle-Right" if velocity.x > 0.0 else "Wiggle-Left")
	else:
		Head.play("Wiggle-Down" if velocity.y > 0.0 else "Wiggle-Up")
		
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
		if has_torso == true and not at_door and arrive_grace <= 0 and Torsohead:
			throw_torso(direction)
	else:
		split_time= split_time-delta
	
	cantpickup = cantpickup - delta
	arrive_grace -= delta
	if boost_time > 0:
		boost_time = boost_time - delta
		if boost_time <= 0:
			SPEED = DEFAULTSPEED
			ACCEL = 6000


	var run_velocity := velocity   # move_and_slide changes velocity, so keep the speed we hit with
	move_and_slide()
	_bump_enemies(run_velocity)
	if throwing==false:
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
	if body != self or has_torso or cantpickup > 0:   # enemies touching the torso don't count
		return
	become_torsohead()
	Torsohead.visible = false
	Torsohead.set_deferred("monitoring", false)   # can't change it directly inside a collision signal
	
	
#THROW IS HERE !  !  ! ! ! ! ! ! ! ! !  ! !
func throw_torso(direction):
	
	Torsohead.global_position = Head.global_position
	Torsohead.VELOCITY = direction * THROW_SPEED
	Torsohead.visible = true
	has_torso = false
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
