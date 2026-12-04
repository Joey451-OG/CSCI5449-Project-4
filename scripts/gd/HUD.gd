extends CanvasLayer
## On-screen HUD. Listens to GSharedBus so it doesn't need a reference to the player.

@onready var health_bar: ProgressBar = %HealthBar
@onready var health_label: Label = %HealthLabel


func _ready() -> void:
	GSharedBus.player_health_changed.connect(_on_player_health_changed)


func _on_player_health_changed(health: float, max_health: float, invulnerable: bool) -> void:
	# The bar always shows the real health; only the label changes during i-frames.
	health_bar.max_value = max_health
	health_bar.value = health
	if invulnerable:
		health_label.text = "∞"
	else:
		health_label.text = "%d / %d" % [ceili(health), ceili(max_health)]
