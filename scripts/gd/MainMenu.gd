extends Control
## Title screen (the project's main scene): Begin starts the game, Bindings opens the
## settings (keybindings, resolution, fullscreen, volume), Bail Out quits.

@onready var begin_button: Button = %BeginButton
@onready var bindings_button: Button = %BindingsButton
@onready var bail_out_button: Button = %BailOutButton
@onready var settings_menu: CanvasLayer = $SettingsMenu


func _ready() -> void:
	get_tree().paused = false
	begin_button.pressed.connect(_on_begin_pressed)
	bindings_button.pressed.connect(_on_bindings_pressed)
	bail_out_button.pressed.connect(_on_bail_out_pressed)
	settings_menu.closed.connect(bindings_button.grab_focus)
	GGameManager.play_music(GGameManager.MAIN_MUSIC_PATH)
	begin_button.grab_focus.call_deferred()


func _on_begin_pressed() -> void:
	begin_button.disabled = true
	GGameManager.play_sfx(GGameManager.Sfx.UI_RESUME)
	GGameManager.start_game()


func _on_bindings_pressed() -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	settings_menu.open()


func _on_bail_out_pressed() -> void:
	bail_out_button.disabled = true
	GGameManager.quit_game()
