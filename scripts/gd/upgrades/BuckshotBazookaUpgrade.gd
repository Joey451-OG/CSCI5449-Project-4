class_name BuckshotBazookaUpgrade
extends Upgrade
## Each stack adds one more rocket to every shot, fanned out in a spread. The first stack
## also makes every rocket smaller and weaker ("baby bombs"); later stacks only add rockets.

## Rockets added to each shot per stack.
@export var ROCKETS_PER_STACK := 1
## Angle between neighbouring rockets in the spread.
@export var SPREAD_DEGREES := 20.0
## Scale applied to each rocket's sprite and explosion radius (first stack only).
@export var ROCKET_SIZE := 0.6
## Scale applied to each rocket's damage (first stack only).
@export var ROCKET_DAMAGE := 0.6


func apply(player: Player) -> void:
	if player.rockets_per_shot <= 1:
		player.rocket_spread_degrees = SPREAD_DEGREES
		player.rocket_size_multiplier *= ROCKET_SIZE
		player.rocket_damage_multiplier *= ROCKET_DAMAGE
	player.rockets_per_shot += ROCKETS_PER_STACK
