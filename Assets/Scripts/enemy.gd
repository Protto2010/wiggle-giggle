class_name Enemy
extends CharacterBody2D
## Shared damage code for every bot (Shieldbot, Cylinderbot, Spideybot extend this).
## Set these per bot in the Inspector (or in the bot's .tscn).

@export var health: int = 3
@export var hurt_by_bump := true      # player running into it hurts it (see Charmovement.gd)
@export var hurt_by_torso := false    # a thrown torso hurts it (see torso_onfloor.gd)
@export var hurt_cooldown := 0.4      # seconds of invincibility after a hit, so one bump = one hit

var _last_hurt := -1000.0

# Bots can override this, e.g. Shieldbot can't be hurt while its shield is up.
func can_be_hurt() -> bool:
	return true

func hurt(amount: int = 1, knockback: Vector2 = Vector2.ZERO) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_hurt < hurt_cooldown or not can_be_hurt():
		return
	_last_hurt = now
	health -= amount
	velocity += knockback
	_flash()
	if health <= 0:
		die()

func die() -> void:
	queue_free()

# quick red flash so you can see the hit landed
func _flash() -> void:
	modulate = Color(1, 0.3, 0.3)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.2)
