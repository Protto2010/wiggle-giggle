extends Area2D
var VELOCITY := Vector2.ZERO
var FRICTION = 1000

const HIT_MIN_SPEED := 300.0   # only hurts while flying, not when lying on the floor

func _ready() -> void:
	body_entered.connect(_on_hit)

func _on_hit(body: Node2D) -> void:
	var enemy := body as Enemy
	if enemy and enemy.hurt_by_torso and VELOCITY.length() >= HIT_MIN_SPEED:
		enemy.hurt(1, VELOCITY.normalized() * 600.0)

func _enter_tree() -> void:
	add_to_group("torso")   # so Char can find it from inside its own scene

# Called every frame. 'delta' is the elapsed time since the previous frame.
const RADIUS := 30.0    # about the torso's collision circle
const BOUNCE := 0.45    # how much speed it keeps when it hits a wall

func _physics_process(delta: float) -> void:
	_move(VELOCITY * delta)
	VELOCITY = VELOCITY.move_toward(Vector2.ZERO, FRICTION * delta)

# Moves the torso, but stops it at walls (StaticBody2D: room walls, dead-end caps,
# the Start scene walls) and bounces it back off them. Enemies and the player are ignored here.
func _move(motion: Vector2) -> void:
	if motion == Vector2.ZERO:
		return
	var space := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + motion + motion.normalized() * RADIUS)
	var skip: Array[RID] = []
	for i in 4:   # skip up to a few non-wall bodies in the way
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		if hit.collider is StaticBody2D:
			global_position = hit.position + hit.normal * RADIUS
			VELOCITY = VELOCITY.bounce(hit.normal) * BOUNCE
			return
		skip.append(hit.rid)
	global_position += motion
