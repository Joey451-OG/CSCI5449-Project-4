class_name Upgrade
extends Resource
## Base class for all player upgrades. Subclasses override apply() to change the player's stats.
## Create one .tres per upgrade (see res://resources/upgrades/) to set its name and description.

## Unique key used to count how many times the player has taken this upgrade.
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
## How many times the player can take this upgrade. 0 = unlimited.
@export var max_stacks := 1


## Applies this upgrade's effect to the player. Called once each time the upgrade is taken.
func apply(_player: Player) -> void:
	push_warning("Upgrade '%s' does not override apply()." % id)
