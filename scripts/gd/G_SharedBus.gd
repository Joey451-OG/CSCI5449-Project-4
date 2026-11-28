extends Node
## Global signal bus so systems (UI, game manager, etc.) can react to events
## without holding references to each other.

## Emitted whenever the player's health changes, including once when the player spawns.
signal player_health_changed(health: float, max_health: float)
## Emitted once when the player's health reaches zero.
signal player_died
