extends CharacterBody2D
var ACCEL := 80000
var FRICTION = 700
var SPEED = 20
var speed = 10*SPEED
var TURN_ACCEL := 1000
var health:int=2
#----------------#
const delay: float = 2
var timer: float = delay/2
var pos: Vector2 
var random: float = randf_range(TAU/-2,TAU/2) #define a random angle
var stage: int = 1
var phasechange: float = 15
const BRAKE := 6000.0
const SPRINT_SPEED := 2500.0
var is_up: bool = false
var is_right: bool = false
var direction:Vector2=Vector2.ZERO
var rand=randi_range(1,4)
#----------------#
@onready var Sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var mChar: CharacterBody2D = get_tree().get_first_node_in_group("player")
#phase1 Keep distance from player
#phase2 stand still(0.5s) and fire bullet
#phase3 deploy a shield that hurts the player when interacted(2s)

var shield: EnemyShield

# touching the bot hurts: half a heart right away, then again every
# TOUCH_DAMAGE_INTERVAL seconds while the player stays in contact
const TOUCH_DAMAGE_INTERVAL := 1.0
var hurtbox: Area2D
var touch_cooldown := 0.0

func _ready() -> void:
	add_to_group("enemy")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_make_shield()
	_make_hurtbox()

# an Area2D the size of the bot's sprite; it only detects, it doesn't block
func _make_hurtbox() -> void:
	hurtbox = Area2D.new()
	hurtbox.name = "Hurtbox"
	var shape := CircleShape2D.new()
	shape.radius = 30.0
	var tex := Sprite.sprite_frames.get_frame_texture(Sprite.animation, 0)
	if tex:
		var size := tex.get_size() * Sprite.scale.abs()
		shape.radius = maxf(size.x, size.y) * 0.5
	var col := CollisionShape2D.new()
	col.shape = shape
	hurtbox.add_child(col)
	add_child(hurtbox)

func _hurt_player_on_touch(delta: float) -> void:
	touch_cooldown -= delta
	if touch_cooldown <= 0.0 and hurtbox.overlaps_body(mChar):
		print("cylinder touched: ", mChar.name)
		get_tree().call_group("health_ui", "take_damage", 1)
		touch_cooldown = TOUCH_DAMAGE_INTERVAL

# builds the shield bubble (shield.gd) as a child, so it moves with the bot
func _make_shield() -> void:
	shield = EnemyShield.new()
	shield.name = "Shield"
	# size it to the bot's sprite, a bit bigger so it surrounds it
	var tex := Sprite.sprite_frames.get_frame_texture(Sprite.animation, 0)
	if tex:
		var size := tex.get_size() * Sprite.scale.abs()
		shield.radius = maxf(size.x, size.y) * 0.5 * 1.4
	add_child(shield)

# animation playback speed follows movement speed:
# moving at `speed` (normal walk) = 1x, slower = slower, sprinting = faster,
# clamped so it never crawls or blurs into a flicker
const ANIM_MIN_SCALE := 0.5
const ANIM_MAX_SCALE := 2.0

# Plays `anim` if this sprite has it, otherwise keeps playing its own animation
# (the bots only have one animation each, e.g. "walk" or "default").
func _play(anim: StringName) -> void:
	Sprite.play(anim if Sprite.sprite_frames.has_animation(anim) else Sprite.animation)

func _animator() -> void:
	var move_speed := velocity.length()
	if move_speed < 20.0:
		Sprite.speed_scale = 1.0
		_play("Wiggle-Idle")
		return
	Sprite.speed_scale = clampf(move_speed / speed, ANIM_MIN_SCALE, ANIM_MAX_SCALE)
	if absf(velocity.x) > absf(velocity.y):
		_play("Wiggle-Right" if velocity.x > 0.0 else "Wiggle-Left")
	else:
		_play("Wiggle-Down" if velocity.y > 0.0 else "Wiggle-Up")

func hurtsp()->void:
	if health>0:
		health-=1
	else:
		queue_free()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(mChar):
		return
	timer-=delta
	#----------------#
	if timer <= 0:
		rand=randi_range(1,2)
		timer = delay
		is_up = not is_up
		is_right = not is_right
		
	#----------------#
	if is_up and rand==1:
		direction=Vector2(0,1)
	elif is_up==false and rand==1:
		direction=Vector2(0,-1)
	elif is_right and rand==2:
		direction=Vector2(1,0)
	elif is_right==false and rand==2:
		direction=Vector2(-1,0)
	velocity = velocity.move_toward(direction * SPRINT_SPEED, ACCEL * 2 * delta)
	move_and_slide()  # actually moves the bot using `velocity`
	_animator()
	_hurt_player_on_touch(delta)
