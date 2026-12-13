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
const BUMP_MIN_SPEED := 300.0   # how fast you must run into an enemy for the bump to hurt it
const BUMP_KNOCKBACK := 900.0
const BUMP_REARM_TIME := 0.15   # must be apart this long before touching the same enemy counts as a new bump
var _last_touch: Dictionary[Node, float] = {}   # enemy -> last time we were touching it
const ANIM_MAX_SCALE := 4.0
var throwing:bool=false
var arrive_grace := 0.25              # ignore Space right after a scene change (the press that used the door)
var at_door := false                # set by SceneDoor: Space goes through the door instead of throwing
static var carried_torso := false   # remembers the torso when the scene changes (Start -> Floor1 -> ...)
static var carried_lhand := false   # same for the hands, so pin form survives going to the next floor
static var carried_rhand := false
var has_lhand := false
var has_rhand := false
var facing := Vector2.RIGHT         # last direction moved in: a throw with no keys held goes this way

## Called when a new game starts (main menu, retry): forget body parts from the last run.
static func new_run() -> void:
	carried_torso = false
	carried_lhand = false
	carried_rhand = false
var hand_amount = 0
var pin_accel = 300

@onready var Head: AnimatedSprite2D = $"AnimatedSprite2D"
@onready var Torsohead: Area2D = get_tree().get_first_node_in_group("torso")
@onready var Lhand: Area2D = get_tree().get_first_node_in_group("lhand")
@onready var Rhand: Area2D = get_tree().get_first_node_in_group("rhand")

func _ready() -> void:
	add_to_group("player")
	become_head()
	# Char is its own scene now, so the pickup signals are connected here instead of in the level scene
	if Torsohead and not Torsohead.body_entered.is_connected(_on_torsoonfloor_body_entered):
		Torsohead.body_entered.connect(_on_torsoonfloor_body_entered)
	if Lhand and not Lhand.body_entered.is_connected(_on_lhand_body_entered):
		Lhand.body_entered.connect(_on_lhand_body_entered)
	if Rhand and not Rhand.body_entered.is_connected(_on_rhand_body_entered):
		Rhand.body_entered.connect(_on_rhand_body_entered)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# hands carried over from the last scene (Floor2 and the boss fight have none lying around)
	if carried_lhand:
		_take_hand(Lhand)
		has_lhand = true
	if carried_rhand:
		_take_hand(Rhand)
		has_rhand = true
	# the torso: scenes without one (the boss fight) still let you keep it
	if carried_torso:
		become_torsohead()
		if Torsohead:
			Torsohead.visible = false
			Torsohead.set_deferred("monitoring", false)
		check_pin()

func _take_hand(hand: Area2D) -> void:
	hand_amount += 1
	if hand:
		hand.visible = false
		hand.set_deferred("monitoring", false)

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

# What the player carries is saved as soon as it changes (not when the scene ends),
# so a new game started from the death screen or menu isn't overwritten by the old player.
func _save_parts() -> void:
	carried_torso = has_torso
	carried_lhand = has_lhand
	carried_rhand = has_rhand
	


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
		facing = direction.normalized()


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
			force_split(direction if direction != Vector2.ZERO else facing)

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
		if has_torso == true and not at_door and arrive_grace <= 0 and Torsohead:
			throw_torso(direction if direction != Vector2.ZERO else facing)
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
	

#BECOMING THINGS FUNCS
func become_torsohead():
	Head.sprite_frames = Torsoheadstate
	DEFAULTSPEED = 400
	SPEED = DEFAULTSPEED
	ACCEL = 15000
	Head.scale = Vector2(0.6,0.6)
	has_torso = true
	_save_parts()
	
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
	if body != self or has_torso or cantpickup > 0:   # enemies touching the torso don't count
		return
	become_torsohead()
	Torsohead.visible = false
	Torsohead.set_deferred("monitoring", false)   # can't change it directly inside a collision signal
	check_pin()
	
#torso THROW IS HERE !  !  ! ! ! ! ! ! ! ! !  ! !
func throw_torso(direction):
	if Torsohead == null:   # a scene with no torso to throw: keep it
		return
	Torsohead.global_position = Head.global_position
	Torsohead.VELOCITY = direction * THROW_SPEED
	Torsohead.visible = true
	has_torso = false
	_save_parts()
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
	if body != self or has_lhand:
		return
	has_lhand = true
	_save_parts()
	_take_hand(Lhand)
	check_pin()
#hand pickup
func _on_rhand_body_entered(body: Node2D) -> void:
	if body != self or has_rhand:
		return
	has_rhand = true
	_save_parts()
	_take_hand(Rhand)
	check_pin()
