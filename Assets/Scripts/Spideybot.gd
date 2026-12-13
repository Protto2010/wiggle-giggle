extends Enemy   # health + hurt() live in enemy.gd
var ACCEL := 8000
var FRICTION = 700
var SPEED = 60          # flees at 600: faster than walking (500), slower than dashing (900)
var speed = 10*SPEED
var TURN_ACCEL := 1000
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

# ---- keeps away from walls: looks around with rays and pushes off the close ones
const WALL_LOOK := 450.0      # how far it "sees" walls
const WALL_PUSH := 1.6        # how strongly walls push compared to where it wants to go
const RAY_DIRS := 12

func _wall_push() -> Vector2:
	var space := get_world_2d().direct_space_state
	var push := Vector2.ZERO
	for i in RAY_DIRS:
		var dir := Vector2.from_angle(TAU * i / RAY_DIRS)
		var q := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * WALL_LOOK)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit and hit.collider is StaticBody2D:
			var closeness := 1.0 - global_position.distance_to(hit.position) / WALL_LOOK
			push -= dir * closeness * closeness
	return push

# distance to the nearest wall from a point (WALL_LOOK if none in sight)
func _clearance(p: Vector2) -> float:
	var space := get_world_2d().direct_space_state
	var best := WALL_LOOK
	for i in 8:
		var q := PhysicsRayQueryParameters2D.create(p, p + Vector2.from_angle(TAU * i / 8) * WALL_LOOK)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit and hit.collider is StaticBody2D:
			best = minf(best, p.distance_to(hit.position))
	return best

# where it wants to go, bent away from nearby walls
func _steer(direction: Vector2) -> Vector2:
	var d := direction + _wall_push() * WALL_PUSH
	return d.normalized() if d.length() > 0.01 else direction

# ---- spawns Cylinderbots every few seconds, up to MAX_MINIONS alive at once
const Cylinderbot := preload("res://PrefabsAndScenes/Cylinderbot.tscn")
const MAX_MINIONS := 3
const MINION_DELAY := Vector2(6.0, 10.0)   # seconds between spawns (random in this range)
var minion_timer := randf_range(3.0, 5.0)
var minions: Array[Node2D] = []

func _spawn_minion(delta: float) -> void:
	minion_timer -= delta
	if minion_timer > 0.0:
		return
	minion_timer = randf_range(MINION_DELAY.x, MINION_DELAY.y)
	minions = minions.filter(func(m): return is_instance_valid(m))
	if minions.size() >= MAX_MINIONS:
		return
	var bot := Cylinderbot.instantiate() as Node2D
	get_parent().add_child(bot)
	bot.global_position = global_position + Vector2.from_angle(randf() * TAU) * 150.0
	minions.append(bot)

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
		SpiderSprite.pause()   # standing still: hold the current frame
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
	sprite.texture = preload("res://Assets/Sprites/Enemy/cannonball.png")   # the ball from the missile art
	sprite.scale = Vector2.ONE * 72.0 / sprite.texture.get_width()   # a bit wider than the 64 px hitbox, so the outline shows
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
		# try a few spots and keep the one farthest from any wall
		var best_clear := -1.0
		for i in 5:
			var p := Charpos + Vector2.from_angle(away_angle + randf_range(-PI/3,PI/3)) * randf_range(650,850)
			var c := _clearance(p)
			if c > best_clear:
				best_clear = c
				pos = p

	#----------------#
	if radius < 850 and stage==1: #dont forget the phases
		var direction := _steer((pos-global_position).normalized())
		var accel := ACCEL
		if direction.dot(velocity.normalized()) < 0.9:
			accel=TURN_ACCEL
		velocity = velocity.move_toward(direction * speed, accel * delta)
		if velocity.length() > speed:
			velocity = velocity.move_toward(velocity.normalized() * speed, BRAKE * delta)
	elif radius>1000 and stage==1:
		var direction := _steer((Charpos-global_position).normalized())
		velocity = velocity.move_toward(direction * SPRINT_SPEED, ACCEL * 2 * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, BRAKE * delta)
	move_and_slide()
	_animator()
	_spawn_minion(delta)


# beating the boss ends the game
const ENDING_SCENE := "res://PrefabsAndScenes/Scenes/Ending.tscn"
func die() -> void:
	get_tree().change_scene_to_file.call_deferred(ENDING_SCENE)
	queue_free()
