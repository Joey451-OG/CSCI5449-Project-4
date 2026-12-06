extends Node
## Global signal bus so systems (UI, game manager, etc.) can react to events
## without holding references to each other.

## Emitted whenever the player's health changes, including once when the player spawns.
## health is always the real value; invulnerable is true while dashing or hurt (i-frames).
signal player_health_changed(health: float, max_health: float, invulnerable: bool)
## Emitted once when the player's health reaches zero.
signal player_died
## Emitted when the player gains an upgrade.
signal upgrade_acquired(upgrade: Upgrade)
## Emitted when a timed upgrade (Upgrade.duration > 0) wears off and leaves the player.
signal upgrade_removed(upgrade: Upgrade)
## Emitted when a wave is cleared and the player should pick one of these upgrades.
## The game is paused until GGameManager.choose_upgrade() is called.
signal upgrade_choices_offered(wave_number: int, choices: Array[Upgrade])
## Emitted once per second of the countdown before each wave (number = 3, 2, 1).
## seconds is how long this number stays up; the HUD fades it out over that time.
signal wave_countdown_tick(number: int, seconds: float)
