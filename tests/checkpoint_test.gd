extends SceneTree

const Game = preload("res://main.gd")

func _initialize() -> void:
	var game = Game.new()
	# Survival depletion outside combat must trigger the same death path;
	# an enemy encounter keeps its own post-hit death resolution.
	game.health = 0.0
	game.danger = false
	assert(game.should_return_from_noncombat_death())
	game.danger = true
	assert(not game.should_return_from_noncombat_death())
	game.health = 1.0
	game.danger = false
	assert(not game.should_return_from_noncombat_death())
	# Holding jump through landing cannot trigger another jump until released.
	assert(game.consume_jump_press(true))
	assert(not game.consume_jump_press(true))
	assert(not game.consume_jump_press(true))
	assert(not game.consume_jump_press(false))
	assert(game.consume_jump_press(true))
	assert(not game.consume_jump_press(true))
	game.consume_jump_press(false)
	# Jump input is buffered briefly before landing and coyote time permits
	# a short grace period after leaving an edge; each jump still costs stamina.
	game.stamina = 30.0
	assert(not game.update_jump_window(0.01, false, true))
	assert(game.update_jump_window(0.01, true, false))
	assert(is_equal_approx(game.stamina, 18.0))
	assert(not game.update_jump_window(0.01, false, false))
	game.stamina = 30.0
	assert(not game.update_jump_window(0.01, true, false))
	assert(game.update_jump_window(0.05, false, true))
	assert(is_equal_approx(game.stamina, 18.0))
	game.stamina = 5.0
	assert(not game.update_jump_window(0.01, true, true))
	assert(is_equal_approx(game.stamina, 5.0))
	game.coyote_jump_time = 0.1
	game.jump_buffer_time = 0.1
	game.reset_transient_combat_state()
	assert(is_equal_approx(game.coyote_jump_time, 0.0) and is_equal_approx(game.jump_buffer_time, 0.0))
	# Death/restart cleanup clears transient combat and input state.
	game.guarding = true
	game.dodge_held = true
	game.jump_key_held = true
	game.dodge_time = 0.2
	game.dodge_cooldown = 0.7
	game.dodge_direction = Vector3.FORWARD
	game.enemy_stagger_time = 1.0
	game.attack_windup = true
	game.attack_clock = 0.6
	game.last_attack_hit = true
	game.recovery_delay = 0.8
	game.sprint_locked = true
	game.reset_transient_combat_state()
	assert(not game.guarding and not game.dodge_held and not game.jump_key_held)
	assert(is_equal_approx(game.dodge_time, 0.0) and is_equal_approx(game.dodge_cooldown, 0.0))
	assert(game.dodge_direction == Vector3.ZERO)
	assert(is_equal_approx(game.enemy_stagger_time, 0.0) and not game.attack_windup)
	assert(is_equal_approx(game.attack_clock, 0.0) and not game.last_attack_hit)
	assert(is_equal_approx(game.recovery_delay, 0.0) and not game.sprint_locked)

	game.save_path = "user://checkpoint_test.save"
	game.memories = 2
	game.objective = 2
	game.helped = true
	game.route = "canon"
	game.forest_memory = false
	game.hunger = 63.0
	game.hydration = 47.0
	game.ration_count = 1
	game.water_count = 2
	game.health = 72.0
	game.stamina = 38.0
	game.save_progress()
	assert(game.read_checkpoint(game.save_path).get("objective", -1) == 2)
	assert(is_equal_approx(game.read_checkpoint(game.save_path).get("hunger", -1.0), 63.0))
	assert(is_equal_approx(game.read_checkpoint(game.save_path).get("hydration", -1.0), 47.0))
	assert(game.read_checkpoint(game.save_path).get("ration_count", -1) == 1)
	assert(game.read_checkpoint(game.save_path).get("water_count", -1) == 2)
	assert(is_equal_approx(float(game.read_checkpoint(game.save_path).get("health", -1.0)), 72.0))
	assert(is_equal_approx(float(game.read_checkpoint(game.save_path).get("stamina", -1.0)), 38.0))	
	assert(game.use_ration())
	assert(game.ration_count == 0 and game.hunger > 63.0)
	assert(game.drink_water())
	assert(game.water_count == 1 and game.hydration > 47.0)
	var before_hunger: float = game.hunger
	var before_hydration: float = game.hydration
	game.advance_survival(10.0, true, true)
	assert(game.hunger < before_hunger and game.hydration < before_hydration)
	var hunger_after_tick: float = game.hunger
	var hydration_after_tick: float = game.hydration
	var health_after_tick: float = game.health
	game.advance_survival(-10.0, true, true)
	assert(is_equal_approx(game.hunger, hunger_after_tick))
	assert(is_equal_approx(game.hydration, hydration_after_tick))
	assert(is_equal_approx(game.health, health_after_tick))

	# Safe-haven recovery restores condition and provides bounded emergency supplies.
	game.health = 65.0
	game.stamina = 12.0
	game.hunger = 40.0
	game.hydration = 35.0
	game.ration_count = 4
	game.water_count = 5
	game.rest_at_safe_haven()
	assert(is_equal_approx(game.health, 85.0))
	assert(is_equal_approx(game.stamina, 100.0))
	assert(is_equal_approx(game.hunger, 65.0))
	assert(is_equal_approx(game.hydration, 65.0))
	assert(game.ration_count == 5 and game.water_count == 5)
	game.rest_at_safe_haven()
	assert(game.health == 100.0 and game.ration_count == 5 and game.water_count == 5)

	# Field treatment consumes both supplies atomically and is unavailable in danger.
	game.health = 70.0
	game.hunger = 50.0
	game.hydration = 40.0
	game.ration_count = 2
	game.water_count = 1
	game.danger = false
	assert(game.prepare_field_treatment())
	assert(is_equal_approx(game.health, 90.0))
	assert(is_equal_approx(game.hunger, 68.0))
	assert(is_equal_approx(game.hydration, 62.0))
	assert(game.ration_count == 1 and game.water_count == 0)
	assert(not game.prepare_field_treatment())
	assert(game.ration_count == 1 and game.water_count == 0)
	game.water_count = 1
	game.danger = true
	assert(not game.prepare_field_treatment())
	assert(game.ration_count == 1 and game.water_count == 1)
	game.danger = false
	game.health = 100.0
	assert(not game.prepare_field_treatment())
	assert(game.ration_count == 1 and game.water_count == 1)

	# Third-person steering accelerates smoothly, brakes on release and limits air control.
	var steered := game.steer_horizontal_velocity(Vector3.ZERO, Vector3(8.0, 0.0, 0.0), 0.1, true)
	assert(is_equal_approx(steered.x, 2.8))
	assert(is_equal_approx(steered.y, 0.0) and is_equal_approx(steered.z, 0.0))
	var braked := game.steer_horizontal_velocity(Vector3(8.0, 0.0, 0.0), Vector3.ZERO, 0.1, true)
	assert(is_equal_approx(braked.x, 4.8))
	var airborne := game.steer_horizontal_velocity(Vector3.ZERO, Vector3(8.0, 0.0, 0.0), 0.1, false)
	assert(is_equal_approx(airborne.x, 1.0))
	var dodge_steer := game.steer_horizontal_velocity(Vector3.ZERO, Vector3(11.0, 0.0, 0.0), 0.1, true, 60.0)
	assert(is_equal_approx(dodge_steer.x, 6.0))
	var unchanged := game.steer_horizontal_velocity(Vector3(3.0, 4.0, 2.0), Vector3.ZERO, -1.0, true)
	assert(is_equal_approx(unchanged.x, 3.0) and is_equal_approx(unchanged.z, 2.0))

	# Critical hunger and dehydration should slow travel and make sprinting costly.
	game.hunger = 15.0
	game.hydration = 100.0
	assert(is_equal_approx(game.survival_movement_multiplier(), 0.85))
	assert(is_equal_approx(game.sprint_stamina_cost_multiplier(), 1.2))
	game.hunger = 100.0
	game.hydration = 15.0
	assert(is_equal_approx(game.survival_movement_multiplier(), 0.72))
	assert(is_equal_approx(game.sprint_stamina_cost_multiplier(), 1.35))
	game.hunger = 15.0
	assert(is_equal_approx(game.survival_movement_multiplier(), 0.612))
	assert(is_equal_approx(game.sprint_stamina_cost_multiplier(), 1.62))
	game.hunger = 100.0
	game.hydration = 100.0
	assert(is_equal_approx(game.survival_movement_multiplier(), 1.0))
	assert(is_equal_approx(game.sprint_stamina_cost_multiplier(), 1.0))

	# Critical wounds affect travel, sprint efficiency and passive recovery; healing clears the penalties.
	game.health = 25.0
	assert(is_equal_approx(game.health_movement_multiplier(), 0.8))
	assert(is_equal_approx(game.health_stamina_cost_multiplier(), 1.25))
	assert(is_equal_approx(game.health_stamina_recovery_multiplier(), 0.75))
	game.health = 25.01
	assert(is_equal_approx(game.health_movement_multiplier(), 1.0))
	assert(is_equal_approx(game.health_stamina_cost_multiplier(), 1.0))
	assert(is_equal_approx(game.health_stamina_recovery_multiplier(), 1.0))

	# Shared stamina budget: dodge/jump costs, exhaustion penalty and safe recovery.
	game.stamina = 30.0
	assert(game.consume_stamina(12.0))
	assert(is_equal_approx(game.stamina, 18.0))
	assert(game.consume_stamina(18.0))
	assert(is_equal_approx(game.stamina, 0.0))
	assert(not game.consume_stamina(1.0))
	assert(not game.consume_stamina(-5.0))
	assert(not game.consume_stamina(INF))
	assert(is_equal_approx(game.stamina_movement_multiplier(), 0.75))
	game.recover_stamina(20.0)
	assert(is_equal_approx(game.stamina, 20.0))
	assert(is_equal_approx(game.stamina_movement_multiplier(), 1.0))
	game.recover_stamina(INF)
	game.recover_stamina(-10.0)
	assert(is_equal_approx(game.stamina, 20.0))
	game.recover_stamina(200.0)
	assert(is_equal_approx(game.stamina, 100.0))

	# A close, timed dodge avoids damage and grants a small stamina counter-reward.
	game.health = 80.0
	game.stamina = 40.0
	game.dodge_time = 0.12
	assert(not game.resolve_incoming_attack(1.8))
	assert(is_equal_approx(game.health, 80.0))
	assert(is_equal_approx(game.stamina, 48.0))
	assert(game.recovery_delay == 0.0)
	assert(is_equal_approx(game.enemy_stagger_time, 1.25))
	game.advance_enemy_stagger(0.5)
	assert(is_equal_approx(game.enemy_stagger_time, 0.75))
	game.advance_enemy_stagger(INF)
	assert(is_equal_approx(game.enemy_stagger_time, 0.75))
	game.advance_enemy_stagger(1.0)
	assert(is_equal_approx(game.enemy_stagger_time, 0.0))
	# A stagger counter spends the opening only at close range and costs stamina.
	game.danger = true
	game.enemy_stagger_time = 1.25
	game.stamina = 30.0
	assert(not game.resolve_stagger_counter(3.5))
	assert(is_equal_approx(game.stamina, 30.0))
	assert(is_equal_approx(game.enemy_stagger_time, 1.25))
	assert(game.resolve_stagger_counter(2.5))
	assert(is_equal_approx(game.stamina, 10.0))
	assert(is_equal_approx(game.enemy_stagger_time, 0.0))
	assert(is_equal_approx(game.attack_clock, 1.0))
	game.enemy_stagger_time = 1.25
	game.stamina = 19.0
	assert(not game.resolve_stagger_counter(2.0))
	assert(is_equal_approx(game.enemy_stagger_time, 1.25))
	assert(is_equal_approx(game.stamina, 19.0))
	game.danger = false
	# Without an active dodge, a close hit deals the established damage.
	game.dodge_time = 0.0
	assert(game.resolve_incoming_attack(1.8))
	assert(is_equal_approx(game.health, 46.0))
	# Guard stance slows recovery; moving and standing recovery retain their rates.
	assert(is_equal_approx(game.stamina_recovery_rate(false, true), 4.0))
	assert(is_equal_approx(game.stamina_recovery_rate(true, false), 12.0))
	assert(is_equal_approx(game.stamina_recovery_rate(false, false), 22.0))
	# Guard trades stamina for reduced damage; an exhausted guard cannot absorb a hit.
	game.health = 80.0
	game.stamina = 30.0
	game.guarding = true
	assert(game.resolve_incoming_attack(1.8))
	assert(is_equal_approx(game.health, 70.0))
	assert(is_equal_approx(game.stamina, 12.0))
	game.health = 80.0
	game.stamina = 10.0
	assert(game.resolve_incoming_attack(1.8))
	assert(is_equal_approx(game.health, 46.0))
	assert(is_equal_approx(game.stamina, 10.0))
	game.guarding = false
	# Out-of-range and invalid distances cannot deal damage or grant stamina.
	game.stamina = 48.0
	assert(not game.resolve_incoming_attack(3.0))
	assert(not game.resolve_incoming_attack(INF))
	assert(is_equal_approx(game.health, 46.0))
	assert(is_equal_approx(game.stamina, 48.0))

	game.objective = 3
	game.hunger = 70.0
	game.hydration = 80.0
	game.ration_count = 3
	game.water_count = 4
	game.health = 71.0
	game.stamina = 42.0
	game.save_progress()
	assert(game.read_checkpoint(game.save_path).get("objective", -1) == 3)
	assert(game.read_checkpoint(game.save_path + ".bak").get("objective", -1) == 2)
	assert(is_equal_approx(float(game.read_checkpoint(game.save_path).get("health", -1.0)), 71.0))
	assert(is_equal_approx(float(game.read_checkpoint(game.save_path).get("stamina", -1.0)), 42.0))

	var legacy_path := "user://checkpoint_legacy.save"
	var legacy_file := FileAccess.open(legacy_path, FileAccess.WRITE)
	assert(legacy_file != null)
	legacy_file.store_var({
		"memories": 1,
		"objective": 1,
		"helped": false,
		"route": "canon",
		"forest_memory": false
	}, false)
	legacy_file.close()
	var migrated := game.read_checkpoint(legacy_path)
	assert(not migrated.is_empty())
	assert(is_equal_approx(float(migrated["hunger"]), 100.0))
	assert(is_equal_approx(float(migrated["hydration"]), 100.0))
	assert(migrated["ration_count"] == 2 and migrated["water_count"] == 2)
	assert(is_equal_approx(float(migrated["health"]), 100.0))
	assert(is_equal_approx(float(migrated["stamina"]), 100.0))

	var invalid_path := "user://checkpoint_invalid.save"
	var invalid_file := FileAccess.open(invalid_path, FileAccess.WRITE)
	assert(invalid_file != null)
	invalid_file.store_var({
		"memories": 0,
		"objective": 999,
		"helped": false,
		"route": "untrusted-route",
		"forest_memory": false
	}, false)
	invalid_file.close()
	assert(game.read_checkpoint(invalid_path).is_empty())

	var damaged_file := FileAccess.open(game.save_path, FileAccess.WRITE)
	assert(damaged_file != null)
	damaged_file.store_var("damaged", false)
	damaged_file.close()
	game.memories = 0
	game.objective = 0
	game.load_progress()
	assert(game.memories == 2)
	assert(game.objective == 2)
	assert(game.helped)
	assert(is_equal_approx(game.hunger, 63.0))
	assert(is_equal_approx(game.hydration, 47.0))
	assert(is_equal_approx(game.health, 72.0))
	assert(is_equal_approx(game.stamina, 38.0))
	assert(game.ration_count == 1 and game.water_count == 2)

	# Replacing a corrupt primary must work on Windows without deleting the
	# last valid backup. The newly written primary becomes the current checkpoint.
	game.objective = 4
	game.save_progress()
	var repaired_primary := game.read_checkpoint(game.save_path)
	var preserved_backup := game.read_checkpoint(game.save_path + ".bak")
	assert(not repaired_primary.is_empty() and repaired_primary.get("objective", -1) == 4)
	assert(not preserved_backup.is_empty() and preserved_backup.get("objective", -1) == 2)

	# Repeated saves rotate an existing backup instead of failing on an occupied
	# destination (the rename-over-existing behavior differs on Windows).
	game.objective = 5
	game.save_progress()
	assert(game.read_checkpoint(game.save_path).get("objective", -1) == 5)
	assert(game.read_checkpoint(game.save_path + ".bak").get("objective", -1) == 4)

	for path in [game.save_path, game.save_path + ".bak", game.save_path + ".tmp", invalid_path, legacy_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.free()
	print("Checkpoint tests passed: write, backup, validation and recovery.")
	quit(0)
