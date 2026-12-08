extends Node

## Every upgrade in the game.
var ALL_UPGRADES: Array[Upgrade] = [
	preload("res://resources/upgrades/bigger_booms.tres"),
	preload("res://resources/upgrades/buckshot_bazooka.tres"),
	preload("res://resources/upgrades/blast_bolt.tres"),
	preload("res://resources/upgrades/bigger_bolt.tres"),
	preload("res://resources/upgrades/bulking_bonanza.tres"),
	preload("res://resources/upgrades/bulking_bomb.tres"),
	preload("res://resources/upgrades/speed_upgrade.tres")
]
## Always offered below the regular choices; picking it is that screen's one pick.
## Not in ALL_UPGRADES, so it never takes one of the UPGRADE_CHOICES slots.
var HEAL_UPGRADE: Upgrade = preload("res://resources/upgrades/heal.tres")

## How many upgrades to offer after each cleared waveas
const UPGRADE_CHOICES := 3
## Each wave starts after a countdown from this number, shown in the middle of the screen.
const COUNTDOWN_FROM := 3
## Seconds each countdown number stays on screen.
const COUNTDOWN_STEP_SECONDS := 1.0
## Seconds between picking an upgrade and asthe countdown starting, so the upgrade
## sound doesn't drown out the first countdown tick.
const COUNTDOWN_DELAY_AFTER_UPGRADE := 0.5

#region Waves
## Enemy types a wave can contain (see WAVES). The BOSS_ types are bigger, tougher versions
## with their own ability (see the Boss export group on each enemy script):
## BOSS_PAWN hits cause Bleed, BOSS_ARCHER fires a spread of arrows, BOSS_LANCER is a group
## of mini-bosses, BOSS_MONK casts a damaging zone on the player.
enum Enemy { PAWN, LANCER, ARCHER, MONK, BOSS_PAWN, BOSS_LANCER, BOSS_ARCHER, BOSS_MONK }

## What spawns in each preset wave, in order: WAVES[0] is wave 1. Each entry maps an Enemy
## type to how many of it spawn; leave a type out for none. Add a line to add a wave.
## For BOSS_LANCER the count is how many groups spawn (see BOSS_GROUP_SIZE).
## These are the built-in waves; players can replace them in WAVE_FILE_PATH (see "Wave file").
const WAVES: Array[Dictionary] = [
	{ Enemy.PAWN: 2 },
	{ Enemy.PAWN: 3, Enemy.MONK: 1 },
	{ Enemy.PAWN: 2, Enemy.ARCHER: 1, Enemy.MONK: 1 },
	{ Enemy.PAWN: 5, Enemy.MONK: 2 },
	{ Enemy.BOSS_PAWN: 1 },
	# Boss 1 ^^^^
	{ Enemy.LANCER: 2, Enemy.MONK: 3 },
	{ Enemy.LANCER: 2, Enemy.ARCHER: 1, Enemy.MONK: 1, Enemy.PAWN: 1 },
	{ Enemy.PAWN: 3, Enemy.LANCER: 2, Enemy.ARCHER: 3, Enemy.MONK: 2 },
	{ Enemy.LANCER: 3, Enemy.ARCHER: 2 ,Enemy.MONK: 5},
	{ Enemy.BOSS_MONK: 1, Enemy.PAWN: 2},
	# Boss 2 ^^^^^
	{ Enemy.LANCER: 4 },
	{ Enemy.PAWN: 4, Enemy.ARCHER: 2, Enemy.BOSS_PAWN: 1, Enemy.MONK: 3 },
	{ Enemy.LANCER: 2, Enemy.PAWN: 3, Enemy.ARCHER: 1, Enemy.MONK: 4 },
	{ Enemy.LANCER: 6, Enemy.MONK: 3 },
	{ Enemy.BOSS_LANCER: 1, Enemy.MONK: 1 },
	# Boss 3 ^^^
	{ Enemy.PAWN: 4, Enemy.MONK: 2 },
	{ Enemy.ARCHER: 2, Enemy.PAWN: 2, Enemy.BOSS_MONK: 2, Enemy.MONK: 2 },
	{ Enemy.LANCER: 2, Enemy.ARCHER: 3, Enemy.BOSS_PAWN: 2, Enemy.BOSS_MONK: 1, Enemy.MONK: 5 },
	{ Enemy.ARCHER: 6, Enemy.MONK: 3 },
	{ Enemy.BOSS_ARCHER: 1, Enemy.MONK: 2, Enemy.PAWN: 2 },
	# Boss 4 ^^^
]
## Endless mode starts once every preset wave is cleared. Each endless wave spawns
## a number of enemies, and each enemy's type is picked at random, weighted by these
## percentages (they're relative chances, so they don't have to add up to 100).
const ENDLESS_PERCENTAGES := {
	Enemy.PAWN: 30.0,
	Enemy.LANCER: 25.0,
	Enemy.ARCHER: 20.0,
	Enemy.MONK: 15.0,
	Enemy.BOSS_PAWN: 4.0,
	Enemy.BOSS_LANCER: 2.0,
	Enemy.BOSS_ARCHER: 2.0,
	Enemy.BOSS_MONK: 2.0,
}
## Added to every ENDLESS_PERCENTAGES (and ENDLESS_BOSS_PERCENTAGES) entry after each endless
## wave is cleared (a flat +5%, not 5% of the value), so rarer types become more common.
## Each stops at 100%.
const ENDLESS_PERCENT_GROWTH_PER_WAVE := 5.0
## Enemies in the first endless wave. After that the count randomly goes up 1, down 1 or
## stays the same (a third each) every wave, kept between ENDLESS_MIN_ENEMIES and
## ENDLESS_MAX_ENEMIES. A boss group (BOSS_GROUP_SIZE) counts as all of its enemies.
const ENDLESS_START_ENEMIES := 12
const ENDLESS_MIN_ENEMIES := 12
const ENDLESS_MAX_ENEMIES := 25

## In endless mode every wave whose number is a multiple of this is a boss wave, like
## waves 5, 10, 15 and 20 in WAVES. Boss waves (and only they) play the boss music: a boss
## that turns up in a normal endless wave doesn't make it a boss wave.
const ENDLESS_BOSS_WAVE_EVERY := 5
## Like ENDLESS_PERCENTAGES, for boss waves: bosses are likely. The first enemy of a boss
## wave is always a boss (picked using just the boss entries).
const ENDLESS_BOSS_PERCENTAGES := {
	Enemy.PAWN: 15.0,
	Enemy.LANCER: 10.0,
	Enemy.ARCHER: 10.0,
	Enemy.MONK: 15.0,
	Enemy.BOSS_PAWN: 20.0,
	Enemy.BOSS_LANCER: 10.0,
	Enemy.BOSS_ARCHER: 10.0,
	Enemy.BOSS_MONK: 10.0,
}
## Enemies in the first endless boss wave; after that it goes up 1, down 1 or stays the same
## each boss wave, like ENDLESS_START_ENEMIES, kept between these two. Boss waves and normal
## waves each keep their own count.
const ENDLESS_BOSS_START_ENEMIES := 3
const ENDLESS_BOSS_MIN_ENEMIES := 3
const ENDLESS_BOSS_MAX_ENEMIES := 10

## Boss max health as a multiple of the normal enemy's.
const BOSS_HEALTH_MULTIPLIER := {
	Enemy.BOSS_PAWN: 6.0,
	Enemy.BOSS_LANCER: 2.0,  # Each of the group.
	Enemy.BOSS_ARCHER: 5.0,
	Enemy.BOSS_MONK: 5.0,
}
## Boss size as a multiple of the normal enemy's. Bigger also means slower and longer reach.
const BOSS_SIZE_MULTIPLIER := {
	Enemy.BOSS_PAWN: 1.6,
	Enemy.BOSS_LANCER: 1.5625,  # 1.25 × 1.25.
	Enemy.BOSS_ARCHER: 1.5,
	Enemy.BOSS_MONK: 1.5,
}
## Boss SPEED as a multiple of the normal enemy's (before the size slowdown). Missing = 1.
const BOSS_SPEED_MULTIPLIER := {
	Enemy.BOSS_PAWN: 1.5,
}
## How many enemies one boss of this type is, spawned close together. Missing = 1.
const BOSS_GROUP_SIZE := {
	Enemy.BOSS_LANCER: 3,
}

func is_boss_type(type: int) -> bool:
	return BOSS_HEALTH_MULTIPLIER.has(type)

## A boss wave plays BOSS_MUSIC_PATH. A preset wave is one when the first type it lists is
## a boss; an endless wave when its number is a multiple of ENDLESS_BOSS_WAVE_EVERY
## (bosses that turn up in other endless waves don't count).
func is_boss_wave(wave_number: int) -> bool:
	if is_endless_wave(wave_number):
		var every: int = _endless_settings.boss_wave_every
		return every > 0 and wave_number % every == 0
	var wave := get_wave_composition(wave_number)
	return not wave.is_empty() and is_boss_type(wave.keys()[0])

## The wave being played (the last one spawned; 0 before the first spawns).
func get_current_wave() -> int:
	var spawner := get_current_spawner()
	return spawner.wave_number if spawner != null else 0

## True once the current run has spawned an endless wave (the menus show "Endless Mode").
func is_in_endless_mode() -> bool:
	var wave := get_current_wave()
	return wave > 0 and is_endless_wave(wave)

## True for waves past the preset ones (see ENDLESS_PERCENTAGES).
func is_endless_wave(wave_number: int) -> bool:
	return wave_number > _waves.size()

## How many of each Enemy type spawn in the given wave (1 = first wave). Endless waves are
## rolled once, in order, and remembered, so asking again gives the same answer.
func get_wave_composition(wave_number: int) -> Dictionary:
	if not is_endless_wave(wave_number):
		return _waves[maxi(wave_number - 1, 0)].duplicate()
	while _endless_waves.size() < wave_number - _waves.size():
		_endless_waves.append(_roll_endless_wave(_endless_waves.size()))
	return _endless_waves[wave_number - _waves.size() - 1].duplicate()

## Rolls the endless wave index + 1 waves past the presets (0 = the first endless wave).
func _roll_endless_wave(index: int) -> Dictionary:
	var settings: Dictionary = _endless_settings
	var boss_wave := is_boss_wave(_waves.size() + index + 1)
	var prefix := "boss_" if boss_wave else ""
	var min_count: int = settings[prefix + "min_enemies"]
	var max_count: int = maxi(settings[prefix + "max_enemies"], min_count)
	# Normal and boss waves each keep their own count, which starts at start_enemies and
	# then moves up 1, down 1 or stays the same (a third each) from one wave to the next.
	var count: int = _endless_boss_count if boss_wave else _endless_enemy_count
	if count < 0:
		count = settings[prefix + "start_enemies"]
	else:
		count += randi_range(-1, 1)
	count = clampi(count, min_count, max_count)
	if boss_wave:
		_endless_boss_count = count
	else:
		_endless_enemy_count = count
	# Every endless wave cleared before this one has added the growth to each percentage.
	var weights := {}
	var percentages: Dictionary = settings[prefix + "percentages"]
	for type: int in percentages:
		var base: float = percentages[type]
		if base > 0.0:
			weights[type] = minf(base + settings.percent_growth_per_wave * index, 100.0)
	var counts := {}
	var remaining := count
	if boss_wave:
		# At least one boss: the first pick only considers the boss types.
		var boss_weights := {}
		for type: int in weights:
			if is_boss_type(type):
				boss_weights[type] = weights[type]
		if boss_weights.is_empty():
			boss_weights[Enemy.BOSS_PAWN] = 1.0  # The file left out every boss: use one anyway.
		var boss := _pick_weighted_type(boss_weights, remaining)
		if boss == -1:
			boss = Enemy.BOSS_PAWN  # Every listed boss group is bigger than the wave.
		counts[boss] = 1
		remaining -= int(BOSS_GROUP_SIZE.get(boss, 1))
	while remaining > 0:
		var type := _pick_weighted_type(weights, remaining)
		if type == -1:
			break  # Nothing left that fits (only boss groups bigger than what's left).
		counts[type] = counts.get(type, 0) + 1
		remaining -= int(BOSS_GROUP_SIZE.get(type, 1))
	# Bosses first, like the boss waves in WAVES.
	var composition := {}
	for boss_first in [true, false]:
		for type: int in Enemy.values():
			if counts.has(type) and is_boss_type(type) == boss_first:
				composition[type] = counts[type]
	return composition

## A random type from weights (type -> weight) whose group fits in room, or -1 if none does.
func _pick_weighted_type(weights: Dictionary, room: int) -> int:
	var total := 0.0
	for type: int in weights:
		if int(BOSS_GROUP_SIZE.get(type, 1)) <= room:
			total += weights[type]
	if total <= 0.0:
		return -1
	var roll := randf() * total
	var last := -1
	for type: int in weights:
		if int(BOSS_GROUP_SIZE.get(type, 1)) > room:
			continue
		last = type
		roll -= weights[type]
		if roll < 0.0:
			return type
	return last

## Forgets the rolled endless waves so a new run rolls its own.
func _reset_endless() -> void:
	_endless_waves.clear()
	_endless_enemy_count = -1
	_endless_boss_count = -1
#endregion

#region Wave file
## Players can make their own waves by editing this file (JSON). It holds:
##   "highest_wave": the best wave reached in endless mode (updated by the game),
##   "custom_waves": false = the game rewrites "waves" and "endless" with the built-in
##       WAVES / ENDLESS_ settings on every launch; set it to true to use your own instead,
##   "waves": a list of waves like WAVES, using Enemy names, e.g. {"PAWN": 2, "MONK": 1},
##   "endless": the ENDLESS_ settings: "percentages" (Enemy name -> percent),
##       "percent_growth_per_wave", "start_enemies", "min_enemies", "max_enemies", and for
##       boss waves "boss_wave_every", "boss_percentages", "boss_start_enemies",
##       "boss_min_enemies", "boss_max_enemies".
## A file that can't be read is left alone (with a warning) and the built-in waves are used.
const WAVE_FILE_PATH := "user://waves.json"

## Best wave reached in endless mode (0 = never got there). Saved in WAVE_FILE_PATH.
var highest_wave := 0
## The preset waves in use: WAVES, or the file's "waves" when "custom_waves" is true.
var _waves: Array[Dictionary] = []
## The endless settings in use (same keys as the file's "endless", types as Enemy values).
var _endless_settings := {}
var _custom_waves := false
## Endless waves rolled so far this run, and the enemy count of the last one.
var _endless_waves: Array[Dictionary] = []
## Enemy counts of the last normal / boss endless wave (-1 = none rolled yet this run).
var _endless_enemy_count := -1
var _endless_boss_count := -1
## True when the file exists but couldn't be read; it is then never overwritten.
var _wave_file_broken := false


## Raises highest_wave (and saves it) when an endless wave beats it.
func _record_wave_reached(wave_number: int) -> void:
	if not is_endless_wave(wave_number) or wave_number <= highest_wave:
		return
	highest_wave = wave_number
	_save_wave_file()


func _default_endless_settings() -> Dictionary:
	return {
		percentages = ENDLESS_PERCENTAGES.duplicate(),
		percent_growth_per_wave = ENDLESS_PERCENT_GROWTH_PER_WAVE,
		start_enemies = ENDLESS_START_ENEMIES,
		min_enemies = ENDLESS_MIN_ENEMIES,
		max_enemies = ENDLESS_MAX_ENEMIES,
		boss_wave_every = ENDLESS_BOSS_WAVE_EVERY,
		boss_percentages = ENDLESS_BOSS_PERCENTAGES.duplicate(),
		boss_start_enemies = ENDLESS_BOSS_START_ENEMIES,
		boss_min_enemies = ENDLESS_BOSS_MIN_ENEMIES,
		boss_max_enemies = ENDLESS_BOSS_MAX_ENEMIES,
	}


## Loads WAVE_FILE_PATH (built-in waves unless it has "custom_waves": true), then writes it
## back so it exists and lists the waves in use.
func _load_wave_file() -> void:
	_waves.assign(WAVES)
	_endless_settings = _default_endless_settings()
	if FileAccess.file_exists(WAVE_FILE_PATH):
		var text := FileAccess.get_file_as_string(WAVE_FILE_PATH)
		var data: Variant = JSON.parse_string(text)
		if not data is Dictionary:
			_wave_file_broken = true
			push_warning("GameManager: couldn't read %s (not valid JSON); using the built-in waves and not saving to it." \
				% ProjectSettings.globalize_path(WAVE_FILE_PATH))
			return
		highest_wave = maxi(int(data.get("highest_wave", 0)), 0)
		_custom_waves = bool(data.get("custom_waves", false))
		if _custom_waves:
			_read_custom_waves(data)
	_save_wave_file()


## Reads "waves" and "endless" from the file's data, keeping the built-in value for
## anything missing or invalid (with a warning).
func _read_custom_waves(data: Dictionary) -> void:
	var waves: Variant = data.get("waves")
	if waves is Array and not (waves as Array).is_empty():
		var parsed: Array[Dictionary] = []
		for i in (waves as Array).size():
			var wave: Variant = waves[i]
			if wave is Dictionary:
				parsed.append(_read_enemy_counts(wave, "waves[%d]" % i))
			else:
				push_warning("GameManager: %s: waves[%d] isn't an object; skipped." % [WAVE_FILE_PATH, i])
		if not parsed.is_empty():
			_waves = parsed
	else:
		push_warning("GameManager: %s: \"waves\" is missing or empty; using the built-in waves." % WAVE_FILE_PATH)
	var endless: Variant = data.get("endless")
	if not endless is Dictionary:
		return
	for key: String in ["percent_growth_per_wave", "start_enemies", "min_enemies", "max_enemies",
			"boss_wave_every", "boss_start_enemies", "boss_min_enemies", "boss_max_enemies"]:
		if (endless as Dictionary).has(key) and (endless[key] is float or endless[key] is int):
			var value: float = endless[key]
			_endless_settings[key] = value if key == "percent_growth_per_wave" else int(value)
	for key: String in ["percentages", "boss_percentages"]:
		if endless.get(key) is Dictionary:
			_endless_settings[key] = _read_enemy_counts(endless[key], "endless." + key, true)


## Converts {"PAWN": 2, ...} to {Enemy.PAWN: 2, ...}, skipping unknown names and bad values.
func _read_enemy_counts(source: Dictionary, where: String, as_float := false) -> Dictionary:
	var result := {}
	for key: Variant in source:
		var name := str(key).to_upper()
		var value: Variant = source[key]
		if not Enemy.has(name):
			push_warning("GameManager: %s: %s has unknown enemy \"%s\" (use one of %s); skipped." \
				% [WAVE_FILE_PATH, where, key, ", ".join(Enemy.keys())])
		elif not (value is float or value is int) or float(value) < 0.0:
			push_warning("GameManager: %s: %s.%s should be a number of at least 0; skipped." % [WAVE_FILE_PATH, where, key])
		else:
			result[Enemy[name]] = float(value) if as_float else int(value)
	return result


## {Enemy.PAWN: 2} -> {"PAWN": 2}, for the file.
func _enemy_counts_to_names(counts: Dictionary) -> Dictionary:
	var result := {}
	for type: int in counts:
		result[Enemy.keys()[type]] = counts[type]
	return result


func _save_wave_file() -> void:
	if _wave_file_broken:
		return
	var waves: Array = []
	for wave in _waves:
		waves.append(_enemy_counts_to_names(wave))
	var endless := _endless_settings.duplicate()
	endless.percentages = _enemy_counts_to_names(_endless_settings.percentages)
	endless.boss_percentages = _enemy_counts_to_names(_endless_settings.boss_percentages)
	var data := {
		highest_wave = highest_wave,
		custom_waves = _custom_waves,
		waves = waves,
		endless = endless,
	}
	var file := FileAccess.open(WAVE_FILE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("GameManager: couldn't save %s (error %d)." % [WAVE_FILE_PATH, FileAccess.get_open_error()])
		return
	file.store_string(JSON.stringify(data, "\t", false))
#endregion

#region Music
## Looping background music: BOSS_MUSIC_PATH during boss waves (see is_boss_wave()), otherwise
## MAIN_MUSIC_PATH. The track is picked when each wave's countdown starts and only changes
## (with a fade) when it differs from what's playing. Plays on MUSIC_BUS, keeps playing while
## paused and across a Restart.
const MAIN_MUSIC_PATH := "res://audio/main_bgk.mp3"
const BOSS_MUSIC_PATH := "res://audio/boss_music.mp3"
const MUSIC_BUS := &"Music"
const MUSIC_VOLUME_DB := 0.0
## Seconds to fade the old track out, and the new one in, when switching.
const MUSIC_FADE_SECONDS := 0.75

var _music_player: AudioStreamPlayer = null
var _music_path := ""
var _music_tween: Tween


## Switches to the track at path (fading out the current one) unless it's already playing.
func play_music(path: String) -> void:
	if path == _music_path:
		return
	_music_path = path
	var stream := load(path) as AudioStream if ResourceLoader.exists(path) else null
	if stream == null:
		push_warning("GameManager: music \"%s\" not found." % path)
		return
	if _music_player == null:
		_music_player = AudioStreamPlayer.new()
		_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
		var has_bus := AudioServer.get_bus_index(MUSIC_BUS) != -1
		if not has_bus:
			push_warning("GameManager: audio bus \"%s\" not found; music will play on Master." % MUSIC_BUS)
		_music_player.bus = MUSIC_BUS if has_bus else &"Master"
		# Loop by restarting, since the imported tracks don't loop on their own.
		_music_player.finished.connect(_music_player.play)
		add_child(_music_player)
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = _music_player.create_tween()
	if _music_player.playing:
		_music_tween.tween_property(_music_player, "volume_db", -60.0, MUSIC_FADE_SECONDS)
	_music_tween.tween_callback(func() -> void:
		_music_player.stream = stream
		_music_player.volume_db = -60.0
		_music_player.play())
	_music_tween.tween_property(_music_player, "volume_db", MUSIC_VOLUME_DB, MUSIC_FADE_SECONDS)


func _update_music_for_wave(wave_number: int) -> void:
	play_music(BOSS_MUSIC_PATH if is_boss_wave(wave_number) else MAIN_MUSIC_PATH)
#endregion

#region Sound effects
## Every sound effect in the game. Play one with GGameManager.play_sfx(GGameManager.Sfx.X).
enum Sfx {
	ENEMY_HURT,
	PLAYER_HURT,
	UPGRADE_SELECTED,
	UI_CLICK,
	UI_QUIT,
	UI_RESUME,
	MONK_HEAL,
	ARCHER_FIRE,
	COUNTDOWN_TICK,
	COUNTDOWN_GO,
	PLAYER_BOLT,
	PLAYER_SHOOT,
	EXPLOSION,
}

const SFX_DIR := "res://audio/sfx/JDWasabi_8bit_sfx/"
## File path for each sound effect. Edit these to change a sound. A missing or empty
## path logs a warning (once per path) and plays nothing; the game keeps running.
const SFX_PATHS := {
	Sfx.ENEMY_HURT: SFX_DIR + "Hit damage 1.wav",
	Sfx.PLAYER_HURT: SFX_DIR + "Boss hit 1.wav",
	Sfx.UPGRADE_SELECTED: SFX_DIR + "Big Egg collect 1.wav",
	Sfx.UI_CLICK: SFX_DIR + "Select 1.wav",
	Sfx.UI_QUIT: SFX_DIR + "Cancel 1.wav",
	Sfx.UI_RESUME: SFX_DIR + "Confirm 1.wav",
	Sfx.MONK_HEAL: SFX_DIR + "Bubble 1.wav",
	Sfx.ARCHER_FIRE: SFX_DIR + "Blow 2.wav",
	## Each wave-countdown number (3, 2, 1).
	Sfx.COUNTDOWN_TICK: SFX_DIR + "Cancel 1.wav",
	## The countdown reaching zero, as the wave spawns.
	Sfx.COUNTDOWN_GO: SFX_DIR + "Confirm 1.wav",
	Sfx.PLAYER_BOLT: SFX_DIR + "Suck 1V2.wav",
	Sfx.PLAYER_SHOOT: SFX_DIR + "Balloon Pop 1.wav",
	Sfx.EXPLOSION: SFX_DIR + "Block Break 1.wav",
}
## Volume offset (dB) for each sound effect. Sounds not listed play at 0 dB.
const SFX_VOLUME_DB := {}
## The same sound won't start again within this many seconds, so e.g. one explosion
## hitting ten enemies plays one hit sound instead of ten stacked on top of each other.
const SFX_MIN_INTERVAL_SECONDS := 0.01
## Audio bus every sound effect plays on (set up in default_bus_layout.tres).
const SFX_BUS := &"SFX"

## Whether we've already warned that SFX_BUS doesn't exist.
var _warned_missing_sfx_bus := false
## Loaded streams by path; null means the path was missing (already warned about).
var _sfx_cache := {}
## Sfx -> time (msec) it last started, for SFX_MIN_INTERVAL_SECONDS.
var _sfx_last_played := {}
#endregion

var _spawner: EnemySpawner = null
## Bumped whenever a countdown starts or the game restarts, so a countdown that was
## running when the scene reloaded doesn't spawn a wave into the new scene.
var _countdown_id := 0


## The gameplay scene "Begin" on the main menu loads.
const GAME_SCENE_PATH := "res://Main.tscn"
const MAIN_MENU_SCENE_PATH := "res://scenes/MainMenu.tscn"


func _ready() -> void:
	_load_wave_file()
	# Autoloads are ready before the main scene, so wait a frame for it to load.
	await get_tree().process_frame
	# Only start waves if the game was launched straight into a level (e.g. running
	# Main.tscn from the editor); the main menu starts them with start_game().
	if get_current_spawner() != null:
		start_waves()


## Loads the gameplay scene and starts the waves (the main menu's Begin button).
func start_game() -> void:
	get_tree().paused = false
	_spawner = null
	_countdown_id += 1
	get_tree().change_scene_to_file(GAME_SCENE_PATH)
	await get_tree().scene_changed
	start_waves()


## Plays the quit sound, waits for it to finish, then closes the game. Disable the
## button that called this first so it can't be pressed twice.
func quit_game() -> void:
	var sfx := play_sfx(Sfx.UI_QUIT)
	if sfx != null:
		await sfx.finished
	get_tree().quit()


## Hooks up the current scene's spawner and spawns the first wave.
## Each cleared wave then offers upgrades; choosing one spawns the next wave.
func start_waves() -> void:
	_reset_endless()
	_spawner = get_current_spawner()
	if _spawner == null:
		push_warning("GameManager: no EnemySpawner in the current scene.")
		return
	if not _spawner.wave_cleared.is_connected(_on_wave_cleared):
		_spawner.wave_cleared.connect(_on_wave_cleared)
	_start_next_wave()


## Returns the EnemySpawner in the current scene, or null if it has none.
func get_current_spawner() -> EnemySpawner:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	for node: Node in get_tree().get_nodes_in_group(EnemySpawner.GROUP):
		if scene == node or scene.is_ancestor_of(node):
			return node as EnemySpawner
	return null


## Reloads the current scene and starts the waves over (used by the Game Over screen).
## Upgrades live on the Player node, so they reset with the scene.
func restart_game() -> void:
	get_tree().paused = false
	_spawner = null
	_countdown_id += 1
	get_tree().reload_current_scene()
	await get_tree().scene_changed
	start_waves()


## Spawns the spawner's next wave, using get_wave_composition() for what it contains.
## Returns the spawned enemies. Start waves with _start_next_wave(), not this.
func spawn_wave() -> Array[BaseEnemy]:
	var spawner := get_current_spawner()
	if spawner == null:
		push_warning("GameManager: no EnemySpawner in the current scene.")
		return []
	var wave_number := spawner.wave_number + 1
	_record_wave_reached(wave_number)
	GSharedBus.wave_started.emit(wave_number)
	return spawner.spawn_wave(get_wave_composition(wave_number))


func get_player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


## Upgrades the player can still take (not already at max stacks).
func get_available_upgrades() -> Array[Upgrade]:
	var player := get_player()
	if player == null:
		return []
	var available: Array[Upgrade] = []
	for upgrade: Upgrade in ALL_UPGRADES:
		if player.can_take_upgrade(upgrade):
			available.append(upgrade)
	return available


## Gives the player an upgrade. Returns false if there's no player or it's at max stacks.
func give_upgrade(upgrade: Upgrade) -> bool:
	var player := get_player()
	return player != null and player.add_upgrade(upgrade)


## Called by the upgrade menu when the player picks an upgrade.
func choose_upgrade(upgrade: Upgrade) -> void:
	give_upgrade(upgrade)
	get_tree().paused = false
	var id := _countdown_id
	# process_always = false: the delay doesn't run while the tree is paused.
	await get_tree().create_timer(COUNTDOWN_DELAY_AFTER_UPGRADE, false).timeout
	if id != _countdown_id:
		return  # The game restarted meanwhile.
	_start_next_wave()


func _on_wave_cleared(wave_number: int) -> void:
	# Deferred: enemies also leave the tree when the scene is being freed, so check
	# afterwards that the spawner is still around before pausing the game.
	if wave_number == _waves.size():
		_offer_endless_mode.call_deferred(wave_number)
	else:
		_offer_upgrades.call_deferred(wave_number)


## After the last preset wave: pauses and asks (EndlessIntroMenu) whether to go on into
## endless mode. continue_into_endless() then offers the usual upgrades.
func _offer_endless_mode(wave_number: int) -> void:
	if not is_instance_valid(_spawner) or not _spawner.is_inside_tree():
		return
	var player := get_player()
	if player == null or player.current_state == Player.STATE.DEAD:
		return
	get_tree().paused = true
	GSharedBus.endless_mode_offered.emit(wave_number)


## The player chose to play on into endless mode: on to the upgrade pick for the wave cleared.
func continue_into_endless() -> void:
	_offer_upgrades(get_current_wave())


## Leaves the run for the main menu.
func go_to_main_menu() -> void:
	get_tree().paused = false
	_spawner = null
	_countdown_id += 1
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _offer_upgrades(wave_number: int) -> void:
	if not is_instance_valid(_spawner) or not _spawner.is_inside_tree():
		return
	var player := get_player()
	if player == null or player.current_state == Player.STATE.DEAD:
		return
	var choices := get_available_upgrades()
	choices.shuffle()
	choices = choices.slice(0, UPGRADE_CHOICES)
	if choices.is_empty() and HEAL_UPGRADE == null:
		_start_next_wave()
		return
	get_tree().paused = true
	GSharedBus.upgrade_choices_offered.emit(wave_number, choices)


## Counts down from COUNTDOWN_FROM (one GSharedBus.wave_countdown_tick per number),
## then spawns the next wave. The countdown stops while the game is paused.
func _start_next_wave() -> void:
	_countdown_id += 1
	var id := _countdown_id
	if is_instance_valid(_spawner):
		_update_music_for_wave(_spawner.wave_number + 1)
		# Shows where the wave will spawn; spawn_wave() then uses those spots and clears it.
		_spawner.preview_wave(get_wave_composition(_spawner.wave_number + 1))
	for number in range(COUNTDOWN_FROM, 0, -1):
		GSharedBus.wave_countdown_tick.emit(number, COUNTDOWN_STEP_SECONDS)
		play_sfx(Sfx.COUNTDOWN_TICK)
		# process_always = false: the timer doesn't run while the tree is paused.
		await get_tree().create_timer(COUNTDOWN_STEP_SECONDS, false).timeout
		if id != _countdown_id:
			return  # The game restarted (or another countdown began) meanwhile.
	if not is_instance_valid(_spawner) or not _spawner.is_inside_tree():
		return
	var player := get_player()
	if player == null or player.current_state == Player.STATE.DEAD:
		_spawner.clear_preview()
		return
	play_sfx(Sfx.COUNTDOWN_GO)
	spawn_wave()


## Plays a sound effect from SFX_PATHS. Returns its player (freed when the sound ends),
## or null if nothing played: the path is missing (a warning is logged once per path)
## or the same sound started less than SFX_MIN_INTERVAL_SECONDS ago.
## Sounds keep playing while the game is paused and across a Restart.
func play_sfx(sfx: Sfx) -> AudioStreamPlayer:
	var now := Time.get_ticks_msec()
	if now - int(_sfx_last_played.get(sfx, -1000000)) < SFX_MIN_INTERVAL_SECONDS * 1000.0:
		return null
	var stream := _load_sfx(sfx)
	if stream == null:
		return null
	_sfx_last_played[sfx] = now
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = _get_sfx_bus()
	player.volume_db = SFX_VOLUME_DB.get(sfx, 0.0)
	# Children of this autoload, so they outlive scene reloads; Always, so UI sounds play while paused.
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
	return player


## Loads (and caches) the stream for a sound effect, or warns and returns null if its path is missing.
func _load_sfx(sfx: Sfx) -> AudioStream:
	var path: String = SFX_PATHS.get(sfx, "")
	if _sfx_cache.has(path):
		return _sfx_cache[path]
	var stream: AudioStream = null
	if path.is_empty():
		push_warning("GameManager: no sound effect path set for Sfx.%s." % Sfx.find_key(sfx))
	elif not ResourceLoader.exists(path):
		push_warning("GameManager: sound effect for Sfx.%s not found at \"%s\"." % [Sfx.find_key(sfx), path])
	else:
		stream = load(path) as AudioStream
		if stream == null:
			push_warning("GameManager: \"%s\" (Sfx.%s) isn't an audio file." % [path, Sfx.find_key(sfx)])
	_sfx_cache[path] = stream
	return stream


## SFX_BUS, or Master (with a one-time warning) if that bus isn't in the bus layout.
func _get_sfx_bus() -> StringName:
	if AudioServer.get_bus_index(SFX_BUS) != -1:
		return SFX_BUS
	if not _warned_missing_sfx_bus:
		_warned_missing_sfx_bus = true
		push_warning("GameManager: audio bus \"%s\" not found; sound effects will play on Master." % SFX_BUS)
	return &"Master"
