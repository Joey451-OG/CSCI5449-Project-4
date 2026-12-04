extends CanvasLayer
## On-screen HUD. Listens to GSharedBus so it doesn't need a reference to the player.

@onready var health_bar: ProgressBar = %HealthBar
@onready var health_label: Label = %HealthLabel
@onready var countdown_label: Label = %CountdownLabel

var _countdown_tween: Tween


func _ready() -> void:
	GSharedBus.player_health_changed.connect(_on_player_health_changed)
	GSharedBus.wave_countdown_tick.connect(_on_wave_countdown_tick)
	countdown_label.visible = false


## Shows the number, then fades it to black and full transparency at the same time
## (the same fade enemies use when they die).
func _on_wave_countdown_tick(number: int, seconds: float) -> void:
	if _countdown_tween != null:
		_countdown_tween.kill()
	countdown_label.text = str(number)
	countdown_label.modulate = Color.WHITE
	countdown_label.visible = true
	_countdown_tween = create_tween()
	_countdown_tween.tween_property(countdown_label, "modulate", Color(0.0, 0.0, 0.0, 0.0), seconds)
	_countdown_tween.tween_callback(countdown_label.hide)


func _on_player_health_changed(health: float, max_health: float, invulnerable: bool) -> void:
	# The bar always shows the real health; only the label changes during i-frames.
	health_bar.max_value = max_health
	health_bar.value = health
	if invulnerable:
		health_label.text = "∞"
	else:
		health_label.text = "%d / %d" % [ceili(health), ceili(max_health)]
