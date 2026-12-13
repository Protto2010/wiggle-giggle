# CODE ARCHIVE
# Old code that was cut from other scripts, kept here in case we want it back.
# Everything in this file is commented out on purpose, so Godot never runs it.
# To reuse something: copy it back and remove the "# " in front of each line.


# ---------------------------------------------------------------------------
# Pin "accelerate forever" (from Charmovement.gd, removed 2026-12-13)
# Replaced by: pin starts at 3x speed and drains to 0, then is forced to split.
# ---------------------------------------------------------------------------

# Inside _physics_process, in the "if direction != Vector2.ZERO:" block,
# just before the velocity = velocity.move_toward(direction * SPEED, ...) line:
#			if is_pin:
#				SPEED += pin_accel * delta

# Inside _physics_process, in the "else:" block (not moving), under the FRICTION line:
#		if is_pin:
#			SPEED = move_toward(SPEED, DEFAULTSPEED, pin_accel * delta)

# In become_pin(), pin used to start at its normal speed:
#	SPEED = DEFAULTSPEED
