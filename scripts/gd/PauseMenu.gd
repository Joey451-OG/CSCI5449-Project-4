extends CanvasLayer
## Pause menu. The Pause action (Esc / P) pauses the game and offers Resume, Restart or Bail Out (quit);
## pressing Pause again resumes. It won't open over the upgrade menu or Game Over screen
## (anything else that already paused the game), or after the player has died.
## Runs while the game is paused (process_mode = Always).

@onready var resume_button: Button = %ResumeButton
@onready var restart_button: Button = %RestartButton
@onready var quit_button: Button = %QuitButton
## "Endless Mode", shown while the run is past the preset waves.
@onready var endless_label: Label = %EndlessLabel


func _ready() -> void:
	hide()
	resume_button.pressed.connect(_resume)
	restart_button.pressed.connect(_on_restart_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("Pause"):
		return
	if visible:
		_resume()
	elif _can_pause():
		_pause()
	else:
		return
	get_viewport().set_input_as_handled()


func _can_pause() -> bool:
	if get_tree().paused:
		return false  # Another menu (upgrade choice, Game Over) already paused the game.
	var player := GGameManager.get_player()
	return player != null and player.current_state != Player.STATE.DEAD


func _pause() -> void:
	get_tree().paused = true
	endless_label.visible = GGameManager.is_in_endless_mode()
	show()
	resume_button.grab_focus.call_deferred()


func _resume() -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_RESUME)
	hide()
	get_tree().paused = false


func _on_restart_pressed() -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	hide()
	GGameManager.restart_game()


func _on_quit_pressed() -> void:
	# Let the quit sound finish before closing the game.
	quit_button.disabled = true
	GGameManager.quit_game()
