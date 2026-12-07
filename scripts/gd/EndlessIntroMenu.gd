extends CanvasLayer
## Shown when the last preset wave is cleared (GSharedBus.endless_mode_offered): explains
## that endless mode starts now, shows the current and highest wave, and offers Back Out
## (to the main menu) or Begin (on to the upgrade pick, then endless mode).
## Runs while the game is paused (process_mode = Always).

@onready var waves_label: Label = %WavesLabel
@onready var back_out_button: Button = %BackOutButton
@onready var begin_button: Button = %BeginButton


func _ready() -> void:
	hide()
	GSharedBus.endless_mode_offered.connect(_on_endless_mode_offered)
	back_out_button.pressed.connect(_on_back_out_pressed)
	begin_button.pressed.connect(_on_begin_pressed)


func _on_endless_mode_offered(wave_number: int) -> void:
	# The record only counts endless waves, so a first-timer's best is the wave just cleared.
	var highest := maxi(GGameManager.highest_wave, wave_number)
	waves_label.text = "Current Wave: %d    Highest Wave: %d" % [wave_number, highest]
	back_out_button.disabled = false
	begin_button.disabled = false
	show()
	begin_button.grab_focus.call_deferred()


func _on_back_out_pressed() -> void:
	back_out_button.disabled = true
	GGameManager.play_sfx(GGameManager.Sfx.UI_QUIT)
	hide()
	GGameManager.go_to_main_menu()


func _on_begin_pressed() -> void:
	begin_button.disabled = true
	GGameManager.play_sfx(GGameManager.Sfx.UI_CLICK)
	hide()
	GGameManager.continue_into_endless()
