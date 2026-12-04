extends AnimatedSprite2D
@onready var parent: Player = $".."

## True from a shot until the "shoot" animation finishes.
var _shooting := false


func _ready() -> void:
	parent.fired.connect(_on_fired)
	parent.hurt.connect(_on_hurt)
	animation_finished.connect(_on_animation_finished)


func _process(_delta: float) -> void:
	flip_h = not parent.isLookingRight

	var anim: StringName
	match parent.current_state:
		parent.STATE.IDLE:
			anim = &"default"
		parent.STATE.MOVING:
			anim = &"walk"
		parent.STATE.DASHING:
			anim = &"dash"
		parent.STATE.DEAD:
			anim = &"death"

	# Hurt, then shooting, override idle/walk; a dash or death cancels shooting.
	if parent.current_state == parent.STATE.IDLE or parent.current_state == parent.STATE.MOVING:
		if parent.is_hurt():
			anim = &"hurt"
		elif _shooting:
			anim = &"shoot"
	else:
		_shooting = false

	# The shoot animation speeds up/slows down with the fire rate so it always lasts
	# exactly one fire cooldown (see Player.get_fire_cooldown()).
	speed_scale = maxf(parent.fire_rate_multiplier, 0.001) if anim == &"shoot" else 1.0

	if anim == &"death" or anim == &"hurt":
		# Non-looping: play() on a finished animation restarts it, so only start it once.
		if animation != anim:
			play(anim)
	elif animation != anim or not is_playing():
		play(anim)


func _on_fired() -> void:
	_shooting = true
	if animation == &"shoot":
		stop()  # Rewind so a rapid second shot restarts the animation.


func _on_hurt() -> void:
	_shooting = false  # Getting hit cancels the shoot animation.
	# Start from the first frame, even if a previous hurt animation is still showing.
	speed_scale = 1.0
	stop()
	play(&"hurt")


func _on_animation_finished() -> void:
	if animation == &"shoot":
		_shooting = false
