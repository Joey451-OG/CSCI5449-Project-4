# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Godot 4.7 2D game ("Billy-Bufords-Beautiful-Big-Bazooka"). Run via the Godot editor — there is no CLI build/run command. Open `project.godot` in Godot 4.7+ to launch. The main scene is `Main.tscn`.

## Architecture

**Player state machine** lives entirely in `scripts/gd/PlayerController.gd` (class `Player`, extends `CharacterBody2D`). The `STATE` enum drives both physics and animation:

- `PlayerController.gd` — owns movement physics, state transitions, and dash logic. All gameplay input is handled here.
- `scripts/gd/player_animated_sprite.gd` — attached to the `PlayerSprite` node; reads `parent.current_state` each frame and calls `play()` accordingly. No logic, just animation dispatch.
- `scripts/gd/Bazooka.gd` — attached to the `Bazooka` `Marker2D`, an invisible rocket launch point that orbits the player toward the mouse (its editor distance from the player sets the orbit radius). Launches a rocket when `parent.bazooka_state` is `FIRING`, then resets it to `IDLE`.

**Upgrades** (`scripts/gd/upgrades/`, data in `resources/upgrades/*.tres`):
- All upgrades extend the `Upgrade` resource (`id`, `display_name`, `description`, `icon`, `max_stacks` where 0 = unlimited) and override `apply(player)`, which changes stat vars on `Player` (e.g. `explosion_radius_multiplier`, `rockets_per_shot`, `dash_leaves_explosion`).
- Upgrades affect enemies only when their `affects_enemies` export is checked (off by default); they then override `apply_to_enemy(enemy)`. `Player.add_upgrade()` calls it on every living enemy, and `BaseEnemy._ready()` calls it for each such upgrade in the player's `upgrades` list, so enemies spawned later get every stack. Example: `BulkingBonanzaUpgrade` raises both the player's and enemies' `MAX_HEALTH` and makes both bigger via `set_size_multiplier()`.
- `Player.add_upgrade()` applies one and emits `GSharedBus.upgrade_acquired`; upgrades in `Player.upgrades` set in the editor are applied on spawn. `GGameManager.ALL_UPGRADES` lists every upgrade; `give_upgrade()` / `get_available_upgrades()` are the entry points for game logic.
- `HUD.gd` shows the player's upgrades top-left (`%UpgradeIcons`): one icon per upgrade `id` with its stack count (`MAX` once it reaches `max_stacks`), rebuilt from `Player.upgrades` on `upgrade_acquired`. An upgrade with no `icon` gets a placeholder (first letter) and a one-time `push_warning`.
- **Heal** (`HealUpgrade`, `resources/upgrades/heal.tres`, `GGameManager.HEAL_UPGRADE`) is not in `ALL_UPGRADES`. `UpgradeMenu.gd` always shows it as a smaller card in `%HealSlot` below the regular cards, so taking it uses up that screen's one pick. It has `instant` set: `Player.add_upgrade()` runs `apply()` but doesn't keep instant upgrades in `upgrades` (no stacks, no HUD icon, no `upgrade_acquired`).
- `HUD.gd` also fades the health bar (and its label) to `HEALTH_BAR_COVERED_TRANSPARENCY` while the player's or any enemy's sprite overlaps it on screen. It checks the visible (non-transparent) pixels of the sprite's current frame, cached per texture, so padding in the sprite sheets doesn't count.
- `Bazooka.gd` reads those stats when spawning rockets; `Rocket.gd` flies its own arc and on landing calls `Explosion.spawn()` with its `radius_scale` / `damage_scale`.
- `scripts/gd/Explosion.gd` (root of `scenes/Explosion.tscn`, an `AnimatedSprite2D`) deals the damage once on spawn, plays its animation, then frees itself. Its range is half the frame width × the node's scale, so scaling the scene changes the blast radius (shown as an orange circle in the editor).

**Size = health ("Big" theme)**:
- Enemies and Billy shrink with health: the sprite scales between `MIN_HEALTH_SIZE` and full size by health / max health (tweened over `SIZE_TWEEN_SECONDS`), so they shrink when hurt and grow back when healed. Only the sprite shrinks, not the hitbox. On enemies this happens in `BaseEnemy._update_health_bar()` (always call it after changing enemy health); on Billy in `Player._emit_health_changed()`, using the real health even while invulnerable.
- Smaller moves faster, bigger moves slower: `get_current_size()` (size_multiplier × health shrink) feeds `SizeSpeed.speed_scale()` (`scripts/gd/SizeSpeed.gd`, tuned by `SIZE_SPEED_EXPONENT`). Both `Player` and `BaseEnemy` multiply `velocity` by `get_speed_scale()` just around `move_and_slide()`, so subclasses keep setting velocity from plain `SPEED`. Billy's dash is scaled too, and `Bazooka.gd` makes bigger rockets (`rocket_size_multiplier`) fly for longer.
- `size_multiplier` (on both `Player` and `BaseEnemy`) is overall size from upgrades. Always change it with `set_size_multiplier()`, which scales children from their editor transforms captured in `_ready()`: the sprite, hitbox and Lancer spear tip, and the player's `∞` icon. The enemy health bar is moved but not resized, and the player's `Shadows` is left alone. `Bazooka.gd` multiplies its orbit radius by the player's `size_multiplier`.
- Melee reach is `BaseEnemy.get_attack_range()` = `ATTACK_RANGE` × the enemy's size × the player's size, so a bulked-up Billy is easier to hit.

**Wave countdown**: every wave (including the first) starts through `GGameManager._start_next_wave()`, which emits `GSharedBus.wave_countdown_tick(number, seconds)` for `COUNTDOWN_FROM`..1, one every `COUNTDOWN_STEP_SECONDS` (pauses with the tree, plays `Sfx.COUNTDOWN_TICK` on each), then plays `Sfx.COUNTDOWN_GO` and spawns the wave. After an upgrade pick, `choose_upgrade()` waits `COUNTDOWN_DELAY_AFTER_UPGRADE` first so the upgrade sound and first tick don't overlap. `HUD.gd` shows each number in `CountdownLabel` (center of the screen) and fades it to black and transparent at once, the same fade as enemy deaths. `_countdown_id` stops a countdown from before a restart from spawning into the new scene. Don't call `spawn_wave()` directly to start a wave.

**Waves** (`G_GameManager.gd`, "Waves" region): `WAVES` lists what each wave spawns, one dictionary per wave (`WAVES[0]` is wave 1) mapping a `GGameManager.Enemy` type to a count. After the last entry it repeats that entry, with every count growing by `ENDLESS_GROWTH_PER_WAVE` per extra wave (rounded up). `get_wave_composition(wave_number)` works out the counts, and `GGameManager.spawn_wave()` passes them to `EnemySpawner.spawn_wave(pawns, lancers, archers, monks)`. The spawner only places enemies (spawn area, scenes) and counts waves (`wave_number`, reset by Restart's scene reload).

**Bosses**: the `BOSS_` values of `GGameManager.Enemy` go in `WAVES` like any other type. `EnemySpawner` spawns the normal enemy's scene and calls `BaseEnemy.make_boss()` before it enters the tree, which multiplies `MAX_HEALTH` (`BOSS_HEALTH_MULTIPLIER`), sets the size (`BOSS_SIZE_MULTIPLIER`, applied in `_ready()` before upgrades), multiplies `SPEED` (`BOSS_SPEED_MULTIPLIER`), sets `DETECT_RANGE` to `INF` so bosses always track the player and sets `is_boss`. `BOSS_GROUP_SIZE` turns one boss into a cluster (the Boss Lancer is 3 mini-bosses). Each enemy script's ability tuning is in its `Boss` export group:
- Boss Pawn: a hit that lands gives the player `resources/upgrades/bleed.tres` (`BleedUpgrade`, `duration` 10s), which adds to `Player.bleed_damage_per_second`. Bleed deals damage once every `BLEED_TICK_SECONDS` (0.5s) through `take_damage(amount, false)`: hurt sound, no hurt animation. A dash blocks the damage (ticks during it are skipped), but the 10s timer keeps counting down. While bleeding, `has_hurt_iframes()` is false, so other hits still play `hurt` but give no i-frames. Pawns hit once per pass through `ATTACK_FRAME` (`_swing_has_hit`), since i-frames can't stop repeats then.
- Boss Archer: `BOSS_ARROW_COUNT` arrows per shot, `BOSS_ARROW_SPREAD_DEGREES` apart.
- Boss Monk (`_update_boss_state()`): never heals or follows allies. It walks toward the player until they're within `ATTACK_RANGE`, and whenever the cooldown is ready plays one `Heal` cycle (`_cast_anim_left`) and drops a `MonkBlightZone` at the player's position. The zone loops `Heal_Effect` for `BOSS_ZONE_DURATION` (3s) and each tick damages whoever is in its radius then: the player and any enemy but the caster. Its Heal animation and effects use `resources/shaders/red_shift_material.tres` (recolors to red, keeping brightness).

**Timed upgrades**: an `Upgrade` with `duration` > 0 wears off. `Player` keeps the seconds left per `id` (`get_upgrade_time_left()`); taking it again restarts the timer even at max stacks. When it runs out every stack is removed, `remove(player)` runs for each, and `GSharedBus.upgrade_removed` fires. The HUD shows the seconds left (one decimal) in place of the stack count.

**Music** (`G_GameManager.gd`, "Music" region): a wave is a boss wave when the first type listed in its `WAVES` entry is a `BOSS_` type (`is_boss_wave()`; dictionaries keep their written order). When each wave's countdown starts, `_start_next_wave()` calls `play_music()` with `BOSS_MUSIC_PATH` or `MAIN_MUSIC_PATH`; it fades over `MUSIC_FADE_SECONDS` only if the track changes. One looping `AudioStreamPlayer` (restarted on `finished`) on the `Music` bus, `PROCESS_MODE_ALWAYS`, child of the autoload, so it plays while paused and survives Restart.

**Sound effects** (`G_GameManager.gd`, "Sound effects" region): each sound is a `GGameManager.Sfx` enum value with a file path in `SFX_PATHS` (optional dB offset in `SFX_VOLUME_DB`). Every sound plays on the `SFX` audio bus (`SFX_BUS`, from `default_bus_layout.tres`); if that bus is missing it warns once and falls back to Master. Play one with `GGameManager.play_sfx(GGameManager.Sfx.X)`: a missing/empty path logs a warning once and plays nothing. Players are children of the autoload with `PROCESS_MODE_ALWAYS`, so sounds play while paused and survive a Restart. The same sound won't restart within `SFX_MIN_INTERVAL_SECONDS` (stops one explosion hitting many enemies from stacking hit sounds). Quit buttons wait for the quit sound to finish before quitting.

**Archer** (`ArcherEnemy.gd` overrides `_update_state()`): never moves and shoots at once. Each shot plays one full `Fire` cycle (`_fire_anim_left`) standing still. Inside its wanted range (`FLEE_DISTANCE`..`PREFERRED_DISTANCE` + `PREFERRED_DISTANCE_SLACK`) it fires as soon as the cooldown is ready and otherwise stands in Idle (`_holding`, which blocks wandering). Outside that range it repositions between shots, and before each shot stops for one full `Idle` cycle (`_windup_left`).

**Monk** (`MonkEnemy.gd` overrides `_update_state()`): heals the most wounded ally within `ATTACK_RANGE`. When nobody there is hurt, it walks toward an ally within `DETECT_RANGE` until that ally is within `ATTACK_RANGE`. It picks the ally by type in `_follow_priority()` (archer, pawn, lancer, monk), keeping its current target among allies of the same type, otherwise taking the closest.

**Pause menu** (`scenes/PauseMenu.tscn`, `scripts/gd/PauseMenu.gd`, instanced in `Main.tscn`): the `Pause` action (Esc / P) pauses the tree and offers Resume, Restart (`GGameManager.restart_game()`) or Quit; Pause again resumes. It only opens when the tree isn't already paused (so never over the upgrade menu or Game Over) and the player is alive.

**Game Over** (`scenes/GameOverMenu.tscn`, `scripts/gd/GameOverMenu.gd`, instanced in `Main.tscn`): on `GSharedBus.player_died` it waits `SHOW_DELAY` seconds for the death animation, pauses the tree, and offers Restart (`GGameManager.restart_game()`, which reloads the scene and calls `start_waves()` again) or Quit.

**Fire rate** (`PlayerController.gd`): the cooldown between shots is the length of the player's `shoot` animation (frames ÷ speed in `sprite_frames/player_character.tres`) divided by `fire_rate_multiplier`. `player_animated_sprite.gd` sets `speed_scale = fire_rate_multiplier` while `shoot` plays, so the animation always lasts exactly one cooldown. Upgrades change fire rate via `fire_rate_multiplier`; change the base rate by editing the animation's speed/frames.

**Hurt / i-frames** (`PlayerController.gd`): when `take_damage()` doesn't kill the player, `_hurt_time_left` is set to the length of the `hurt` animation and `hurt` is emitted; `player_animated_sprite.gd` plays `hurt` (over idle/walk/shoot). Invulnerability (health `INF`; the HUD bar keeps the real health length but its label shows `∞`; and the `InvulnerableIcon` label above the player shows `∞`) is on whenever the player is dashing or hurt (hurt only counts while `has_hurt_iframes()`, i.e. not bleeding) — always change it through `_update_invulnerability()`, never `_set_invulnerable()` directly, so ending a dash doesn't cancel hurt i-frames (or vice versa). Change the i-frame length by editing the `hurt` animation's speed/frames.

**Dash system** (`PlayerController.gd`):
- Requires `DASH_INPUTS_NEEDED` presses of the `Dash` action (spacebar) while moving.
- `_dash_time_left` counts down from `DASH_ANIMATION_LENGTH_IN_SECONDS`. Elapsed time is derived as `DASH_ANIMATION_LENGTH_IN_SECONDS - _dash_time_left`.
- Player velocity is only applied during the "empty" frames of the dash animation (frames `DASH_MOVE_START_FRAME` through `DASH_MOVE_END_FRAME`, inclusive); velocity is zeroed in the wind-up and recovery frames.
- During those same blank frames the player phases through (gets a collision exception with) every `PhysicsBody2D` in a group listed in `PHASE_THROUGH_GROUPS` (default `["enemy"]`); everything else stays solid.
- The player is invulnerable for the whole dash: `health` is set to `INF` and the real value is held in `_health_before_dash` (heals apply to it), then restored when the dash ends. `player_health_changed` sends the real health plus an `invulnerable` flag, and the HUD label shows `∞` while it's set; arrows pass through while `Player.is_invulnerable()` is true.
- Frame timing is computed from `DASH_FRAME_COUNT` and `DASH_ANIMATION_LENGTH_IN_SECONDS` — adjust those constants if the animation changes.

**Input actions** (defined in `project.godot`): `Left`, `Right`, `Up`, `Down` (WASD + arrow keys), `Dash` (spacebar), `Fire`, `Pause` (Esc / P).

**Sprite frames** are stored as `.tres` resources in `sprite_frames/`. Animation names used: `default`, `walk`, `dash`, `shoot`, `hurt`, `death` (player).

## Motion mode

`CharacterBody2D.motion_mode` is set to `1` (Floating) — there is no gravity; movement is free in all four directions.
