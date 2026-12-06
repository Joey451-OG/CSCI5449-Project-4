class_name Upgrade
extends Resource
## Base class for all player upgrades. Subclasses override apply() to change the player's stats,
## and optionally apply_to_enemy() to also change every enemy's stats.
## Create one .tres per upgrade (see res://resources/upgrades/) to set its name and description.

## Unique key used to count how many times the player has taken this upgrade.
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
## How many times the player can take this upgrade. 0 = unlimited.
@export var max_stacks := 1
## Only upgrades with this on affect enemies (through apply_to_enemy()). Off by default.
@export var affects_enemies := false
## One-off effects (e.g. Heal): apply() runs when taken, but the upgrade isn't kept in
## Player.upgrades, so it has no stacks and no HUD icon.
@export var instant := false


## Applies this upgrade's effect to the player. Called once each time the upgrade is taken.
func apply(_player: Player) -> void:
	push_warning("Upgrade '%s' does not override apply()." % id)


## Applies this upgrade's effect to one enemy. Only called when affects_enemies is true: on every
## living enemy when the upgrade is taken, and on each enemy that spawns afterwards (once per stack).
func apply_to_enemy(_enemy: BaseEnemy) -> void:
	pass
