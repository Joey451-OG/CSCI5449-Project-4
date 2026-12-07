class_name PauseMenu
extends CanvasLayer
## Pause menu. The Pause action (Esc / P) pauses the game and offers Resume, Restart,
## Bindings (the settings menu) or Main Menu; pressing Pause again resumes. It also opens
## over the upgrade screen (any menu in COVERABLE_GROUP), hiding it until Resume. It won't
## open over Game Over or the endless-mode screen (anything else that already paused the
## game), or after the player has died.
## Runs while the game is paused (process_mode = Always).

## Menus that pause the game but that the pause menu may still open over. While the pause
## menu is up they're hidden, then shown again (with their focus back) on Resume.
const COVERABLE_GROUP := &"pause_coverable_menu"

@onready var center: Control = $Center
@onready var resume_button: Button = %ResumeButton
@onready var restart_button: Button = %RestartButton
@onready var settings_button: Button = %SettingsButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var settings_menu: CanvasLayer = $SettingsMenu
## "Endless Mode", shown while the run is past the preset waves.
@onready var endless_label: Label = %EndlessLabel

## Menus hidden by this pause, to show again on Resume.
var _covered_menus: Array[CanvasLayer] = []
## What had keyboard focus before pausing (e.g. an upgrade card), given back on Resume.
var _focus_before: Control = null
## True when the game was already paused (by a covered menu): Resume leaves it paused.
var _was_paused := false


func _ready() -> void:
	hide()
	resume_button.pressed.connect(_resume)
	restart_button.pressed.connect(_on_restart_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	settings_menu.closed.connect(_on_settings_closed)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("Pause"):
		return
	if settings_menu.visible:
		return  # The settings menu closes itself on Pause.
	if visible:
		_resume()
	elif _can_pause():
		_pause()
	else:
		return
	get_viewport().set_input_as_handled()


func _can_pause() -> bool:
	var player := GGameManager.get_player()
	if player == null or player.current_state == Player.STATE.DEAD:
		return false
	if not get_tree().paused:
		return true
	# Already paused: only by a menu the pause menu may cover (the upgrade screen).
	return not _visible_coverable_menus().is_empty()


func _visible_coverable_menus() -> Array[CanvasLayer]:
	var menus: Array[CanvasLayer] = []
	for node in get_tree().get_nodes_in_group(COVERABLE_GROUP):
		var menu := node as CanvasLayer
		if menu != null and menu.visible:
			menus.append(menu)
	return menus


func _pause() -> void:
	_was_paused = get_tree().paused
	_focus_before = get_viewport().gui_get_focus_owner()
	_covered_menus = _visible_coverable_menus()
	for menu in _covered_menus:
		menu.hide()
	get_tree().paused = true
	endless_label.visible = GGameManager.is_in_endless_mode()
	center.show()
	show()
	resume_button.grab_focus.call_deferred()


func _resume() -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_RESUME)
	hide()
	for menu in _covered_menus:
		if is_instance_valid(menu):
			menu.show()
	_covered_menus.clear()
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	_focus_before = null
	get_tree().paused = _was_paused


func _on_restart_pressed() -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	hide()
	GGameManager.restart_game()


func _on_settings_pressed() -> void:
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	center.hide()  # The settings panel replaces the pause buttons until Back.
	settings_menu.open()


func _on_settings_closed() -> void:
	center.show()
	settings_button.grab_focus()


func _on_main_menu_pressed() -> void:
	main_menu_button.disabled = true
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	GGameManager.go_to_main_menu()
