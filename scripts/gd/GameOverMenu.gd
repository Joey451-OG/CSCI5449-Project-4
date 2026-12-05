extends CanvasLayer
## "Game Over" screen. Appears a moment after GSharedBus.player_died (so the death
## animation can play), pauses the game, and offers Restart or Quit.
## Runs while the game is paused (process_mode = Always).

## Seconds to wait after the player dies before showing the screen.
@export var SHOW_DELAY := 1.5

@onready var restart_button: Button = %RestartButton
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	hide()
	GSharedBus.player_died.connect(_on_player_died)
	restart_button.pressed.connect(_on_restart_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func _on_player_died() -> void:
	await get_tree().create_timer(SHOW_DELAY).timeout
	if not is_inside_tree():
		return
	get_tree().paused = true
	show()
	restart_button.grab_focus.call_deferred()


func _on_restart_pressed() -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	GGameManager.restart_game()


func _on_quit_pressed() -> void:
	# Let the quit sound finish before closing the game.
	quit_button.disabled = true
	var sfx := GGameManager.play_sfx(GGameManager.Sfx.UI_QUIT)
	if sfx != null:
		await sfx.finished
	get_tree().quit()
