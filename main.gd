extends Node3D
var player: CharacterBody3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.2
# Reusable camera collision volume; retract immediately, extend smoothly.
var camera_probe := SphereShape3D.new()
var camera_fraction := 1.0
var status: Label
var health_bar: ProgressBar
var stamina_bar: ProgressBar
var hunger_bar: ProgressBar
var hydration_bar: ProgressBar
var paused := false
var pause_panel: PanelContainer
var spawn := Vector3(0, 1, 8)
var memories := 0
var objective := 0
var stamina := 100.0
var hunger := 100.0
var hydration := 100.0
var ration_count := 2
var water_count := 2
var markers: Array[Label3D] = []
var hint := ""
var dialogue := ""
var dialogue_timer := 0.0
var helped := false
var health := 100.0
var danger := false
var pursuer: CharacterBody3D
var sprint_locked := false
var dodge_held := false
var jump_key_held := false
var coyote_jump_time := 0.0
var jump_buffer_time := 0.0
var guarding := false
var route := "canon"
var pursuit_time := 0.0
var safe_time := 0.0
var attack_clock := 0.0
var attack_windup := false
var last_attack_hit := false
var enemy_stagger_time := 0.0
var forest_memory := false
var threat_label: Label3D
var dodge_time := 0.0
var dodge_cooldown := 0.0
var dodge_direction := Vector3.ZERO
var recovery_delay := 0.0
var enemy_heading := Vector3.ZERO
var threat_visual: MeshInstance3D
var threat_material: StandardMaterial3D
var checkpoint_positions: Array[Vector3] = [Vector3(0,1,8), Vector3(0,1,-5), Vector3(0,1,-16), Vector3(0,1,8), Vector3(0,1,39), Vector3(0,1,44), Vector3(0,1,58), Vector3(0,1,44), Vector3(0,1,84), Vector3(0,1,102), Vector3(0,1,118), Vector3(0,1,118), Vector3(0,1,102), Vector3(0,1,118)]
var save_path := "user://chronicles.save"
# Save transaction: validate a temporary file before replacing the checkpoint.
# Keep the last valid checkpoint as a fallback; legacy dictionaries remain readable.
func read_checkpoint(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data = file.get_var(false)
	file.close()
	if not data is Dictionary:
		return {}
	for key in ["memories", "objective", "helped", "route", "forest_memory"]:
		if not data.has(key):
			return {}
	if typeof(data["memories"]) != TYPE_INT or typeof(data["objective"]) != TYPE_INT:
		return {}
	if typeof(data["helped"]) != TYPE_BOOL or typeof(data["forest_memory"]) != TYPE_BOOL:
		return {}
	if typeof(data["route"]) != TYPE_STRING:
		return {}
	# Version 2 adds persistent health and stamina. Older checkpoints migrate safely.
	if not data.has("hunger"): data["hunger"] = 100.0
	if not data.has("hydration"): data["hydration"] = 100.0
	if not data.has("ration_count"): data["ration_count"] = 2
	if not data.has("water_count"): data["water_count"] = 2
	if not data.has("health"): data["health"] = 100.0
	if not data.has("stamina"): data["stamina"] = 100.0
	for resource in ["hunger", "hydration", "health", "stamina"]:
		if typeof(data[resource]) not in [TYPE_FLOAT, TYPE_INT]:
			return {}
		var amount := float(data[resource])
		if not is_finite(amount) or amount < 0.0 or amount > 100.0:
			return {}
	if typeof(data["ration_count"]) != TYPE_INT or typeof(data["water_count"]) != TYPE_INT:
		return {}
	if data["ration_count"] < 0 or data["ration_count"] > 20 or data["water_count"] < 0 or data["water_count"] > 20:
		return {}
	data["save_version"] = 2
	if data["route"] not in ["canon", "IF: huida", "IF: soledad"]:
		return {}
	if data["memories"] < 0 or data["objective"] < 0 or data["objective"] >= checkpoint_positions.size():
		return {}
	return data

func save_progress():
	var temporary := save_path + ".tmp"
	var backup := save_path + ".bak"
	var data := {"memories": memories, "objective": objective, "helped": helped, "route": route, "forest_memory": forest_memory, "hunger": hunger, "hydration": hydration, "ration_count": ration_count, "water_count": water_count, "health": health, "stamina": stamina, "save_version": 2}
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_warning("No se pudo abrir el guardado temporal.")
		return
	file.store_var(data, false)
	file.flush()
	file.close()
	if read_checkpoint(temporary) != data:
		push_warning("Guardado temporal inválido; se conserva el anterior.")
		return
	var primary_is_valid := not read_checkpoint(save_path).is_empty()
	# Windows cannot reliably rename over an existing destination. Rotate a valid
	# primary only after removing the previous backup; never discard a valid backup
	# when the primary is already corrupt.
	if primary_is_valid and FileAccess.file_exists(backup):
		var backup_remove_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(backup))
		if backup_remove_error != OK:
			push_warning("No se pudo preparar la copia de respaldo; se conserva el guardado actual.")
			return
	if FileAccess.file_exists(save_path):
		if primary_is_valid:
			if DirAccess.rename_absolute(save_path, backup) != OK:
				push_warning("No se pudo conservar la copia del guardado.")
				return
		else:
			# The temporary file has already passed validation, so the corrupt primary
			# can be removed while the last known-good .bak remains untouched.
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path)) != OK:
				push_warning("El guardado principal está dañado y no se pudo reemplazar.")
				return
	if DirAccess.rename_absolute(temporary, save_path) != OK:
		# If rotation succeeded but publishing failed, restore the previous primary.
		if primary_is_valid and FileAccess.file_exists(backup) and not FileAccess.file_exists(save_path):
			DirAccess.rename_absolute(backup, save_path)
		push_warning("No se pudo publicar el guardado; se conserva la última copia válida.")

func load_progress():
	var data := read_checkpoint(save_path)
	if data.is_empty():
		data = read_checkpoint(save_path + ".bak")
	if data.is_empty():
		data = read_checkpoint(save_path + ".tmp")
	if data.is_empty():
		return
	memories = data["memories"]
	objective = data["objective"]
	helped = data["helped"]
	route = data["route"]
	forest_memory = data["forest_memory"]
	hunger = float(data["hunger"])
	hydration = float(data["hydration"])
	ration_count = data["ration_count"]
	water_count = data["water_count"]
	health = float(data["health"])
	stamina = float(data["stamina"])

func use_ration() -> bool:
	if ration_count <= 0 or hunger >= 100.0:
		return false
	ration_count -= 1
	hunger = minf(100.0, hunger + 38.0)
	return true

func drink_water() -> bool:
	if water_count <= 0 or hydration >= 100.0:
		return false
	water_count -= 1
	hydration = minf(100.0, hydration + 45.0)
	return true

# A safe haven offers a limited resupply, not a full inventory reset.
# Combine one ration and one water into a field treatment outside combat.
# Costs are checked before mutation so a failed preparation never consumes supplies.
func prepare_field_treatment() -> bool:
	if danger or health >= 100.0 or ration_count < 1 or water_count < 1:
		return false
	ration_count -= 1
	water_count -= 1
	health = minf(100.0, health + 20.0)
	hunger = minf(100.0, hunger + 18.0)
	hydration = minf(100.0, hydration + 22.0)
	return true

func rest_at_safe_haven() -> void:
	health = minf(100.0, health + 20.0)
	stamina = 100.0
	hunger = minf(100.0, hunger + 25.0)
	hydration = minf(100.0, hydration + 30.0)
	ration_count = mini(5, ration_count + 1)
	water_count = mini(5, water_count + 1)

func advance_survival(delta: float, sprinting: bool, moving: bool) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	var exertion := 1.6 if sprinting else (1.0 if moving else 0.55)
	hunger = maxf(0.0, hunger - delta * 0.075 * exertion)
	hydration = maxf(0.0, hydration - delta * 0.14 * exertion)
	if hunger <= 0.0:
		health = maxf(0.0, health - delta * 1.2)
	if hydration <= 0.0:
		health = maxf(0.0, health - delta * 2.0)

# Starvation and dehydration can be fatal even outside an active enemy encounter.
func should_return_from_noncombat_death() -> bool:
	return not danger and health <= 0.0

# Survival pressure affects traversal before it becomes lethal.
# Values are clamped so low needs remain challenging but never freeze movement.
func survival_movement_multiplier() -> float:
	var multiplier := 1.0
	if hunger <= 15.0:
		multiplier *= 0.85
	if hydration <= 15.0:
		multiplier *= 0.72
	return multiplier

# Smooth horizontal steering keeps the third-person controller responsive without snapping.
# A stronger acceleration is supplied during dodge; airborne steering remains deliberately weaker.
func steer_horizontal_velocity(current: Vector3, desired: Vector3, delta: float, grounded: bool, acceleration: float = 28.0) -> Vector3:
	if not is_finite(delta) or delta <= 0.0 or not is_finite(acceleration) or acceleration <= 0.0:
		return Vector3(current.x, 0.0, current.z)
	var target := Vector3(desired.x, 0.0, desired.z)
	var velocity := Vector3(current.x, 0.0, current.z)
	var rate := acceleration if not target.is_zero_approx() else (32.0 if grounded else 2.5)
	if not grounded:
		rate = minf(rate, 10.0) if not target.is_zero_approx() else rate
	return velocity.move_toward(target, rate * delta)

func sprint_stamina_cost_multiplier() -> float:
	var multiplier := 1.0
	if hunger <= 15.0:
		multiplier *= 1.2
	if hydration <= 15.0:
		multiplier *= 1.35
	return multiplier

# Stamina actions share one validated budget so dodges and jumps cannot overdraw it.
func consume_stamina(amount: float) -> bool:
	if not is_finite(amount) or amount <= 0.0 or stamina < amount:
		return false
	stamina = maxf(0.0, stamina - amount)
	return true

func recover_stamina(amount: float) -> void:
	if not is_finite(amount) or amount <= 0.0:
		return
	stamina = minf(100.0, stamina + amount)

# Exhaustion affects traversal without making the player immobile.
func stamina_movement_multiplier() -> float:
	return 0.75 if stamina <= 10.0 else 1.0

# Wounds have a readable, reversible impact on traversal and exertion.
# Critical health slows movement; sprinting becomes less efficient and recovery weaker.
func health_movement_multiplier() -> float:
	return 0.8 if health <= 25.0 else 1.0

func health_stamina_cost_multiplier() -> float:
	return 1.25 if health <= 25.0 else 1.0

func health_stamina_recovery_multiplier() -> float:
	return 0.75 if health <= 25.0 else 1.0

# Guarding trades safety for a deliberately slower stamina economy.
func stamina_recovery_rate(moving: bool, is_guarding: bool) -> float:
	if is_guarding:
		return 4.0
	return 22.0 if not moving else 12.0

# Jump is edge-triggered: holding the key through landing cannot auto-hop.
func consume_jump_press(is_down: bool) -> bool:
	var pressed := is_down and not jump_key_held
	jump_key_held = is_down
	return pressed

# Small coyote and input-buffer windows make platform transitions forgiving
# without enabling repeated jumps or bypassing the shared stamina budget.
func update_jump_window(delta: float, grounded: bool, pressed: bool) -> bool:
	if not is_finite(delta) or delta < 0.0:
		return false
	if grounded:
		coyote_jump_time = 0.12
	else:
		coyote_jump_time = maxf(0.0, coyote_jump_time - delta)
	if pressed:
		jump_buffer_time = 0.12
	else:
		jump_buffer_time = maxf(0.0, jump_buffer_time - delta)
	if coyote_jump_time <= 0.0 or jump_buffer_time <= 0.0:
		return false
	if not consume_stamina(12.0):
		return false
	coyote_jump_time = 0.0
	jump_buffer_time = 0.0
	return true

# A correctly timed dodge rewards a brief recovery opportunity.
# Only a close-range strike can trigger the reward; distant attacks do nothing.
func advance_enemy_stagger(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0:
		return
	enemy_stagger_time = maxf(0.0, enemy_stagger_time - delta)

func resolve_incoming_attack(distance: float) -> bool:
	if not is_finite(distance) or distance < 0.0 or distance >= 2.4:
		return false
	if dodge_time > 0.0:
		recover_stamina(8.0)
		enemy_stagger_time = 1.25
		attack_windup = false
		recovery_delay = 0.0
		hint = "Esquiva precisa: recuperaste 8 puntos de resistencia. ¡Aprovecha la apertura!"
		return false
	if guarding and consume_stamina(18.0):
		health = maxf(0.0, health - 10.0)
		hint = "Bloqueaste el golpe, pero consumiste 18 puntos de resistencia."
		return true
	health = maxf(0.0, health - 34.0)
	hint = "La bestia te alcanzó." if objective == 6 else "Elsa te alcanzó. Aprovecha su recuperación."
	return true

# Spend the stagger window on a close-range counter; never damage from afar.
func resolve_stagger_counter(distance: float) -> bool:
	if not is_finite(distance) or distance < 0.0 or distance > 3.0:
		return false
	if enemy_stagger_time <= 0.0 or not danger or not consume_stamina(20.0):
		return false
	enemy_stagger_time = 0.0
	attack_windup = false
	attack_clock = 1.0
	hint = "Contraataque: aprovechaste la apertura y ganaste distancia."
	return true

func reset_transient_combat_state() -> void:
	# Clear held inputs and combat timers between lives or story restarts.
	guarding = false
	dodge_held = false
	jump_key_held = false
	coyote_jump_time = 0.0
	jump_buffer_time = 0.0
	dodge_time = 0.0
	dodge_cooldown = 0.0
	dodge_direction = Vector3.ZERO
	enemy_stagger_time = 0.0
	attack_windup = false
	attack_clock = 0.0
	last_attack_hit = false
	recovery_delay = 0.0
	sprint_locked = false

func return_by_death():
	reset_transient_combat_state()
	var sanctuary_checkpoint := objective >= 8 and route == "canon"
	var mansion_checkpoint := objective >= 4 and route == "canon"
	danger = false
	pursuer.hide()
	pursuer.collision_layer = 0
	memories += 1
	objective = 8 if sanctuary_checkpoint else (4 if mansion_checkpoint else 0)
	helped = mansion_checkpoint
	route = "canon"
	dodge_time = 0.0
	dodge_cooldown = 0.0
	sprint_locked = false
	recovery_delay = 0.0
	health = 100.0
	stamina = 100.0
	hunger = 100.0
	hydration = 100.0
	player.position = checkpoint_positions[objective]
	player.velocity = Vector3.ZERO
	camera_fraction = 0.0
	hint = "Recuerdo: vuelve a investigar la barrera del Santuario." if sanctuary_checkpoint else ("Recuerdo: el bosque es peligroso. Advierte a Rem." if mansion_checkpoint else "Recuerdo: Elsa es demasiado fuerte. Busca a Reinhard.")
	dialogue = "Subaru: He vuelto... pero recuerdo todo."
	dialogue_timer = 7.0
	save_progress()
func start_pursuit():
	danger = true
	pursuit_time = 0.0
	safe_time = 0.0
	attack_clock = 0.0
	attack_windup = false
	enemy_stagger_time = 0.0
	pursuer.position = targets[2] + Vector3(0, 1, -2)
	pursuer.show()
	pursuer.collision_layer = 2
	threat_label.text = "ELSA · amenaza provisional"
	hint = "Elsa te persigue. Corre, esquiva y busca la salida."

var targets: Array[Vector3] = [Vector3(-6,0,-5),Vector3(7,0,-13),Vector3(0,0,-23),Vector3(0,0,26),Vector3(0,0,44),Vector3(-7,0,58),Vector3(7,0,69), Vector3(0,0,72), Vector3(0,0,91), Vector3(0,0,112), Vector3(-5,0,118), Vector3(5,0,102), Vector3(0,0,112)]
func block(pos: Vector3, dimensions: Vector3, color: Color):
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dimensions
	mesh.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	collision.shape = box
	body.add_child(collision)
func roof(pos: Vector3):
	var node := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(7.8,2.1,6.8)
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#87524b")
	node.material_override = mat
	add_child(node)
	node.position = pos + Vector3.UP * 1.05
# Stylized scenery study, not final character or environment art.
func decor_mesh(pos: Vector3, shape: Mesh, color: Color):
	var node := MeshInstance3D.new()
	node.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	node.material_override = material
	add_child(node)
	node.position = pos

func decor_tree(pos: Vector3, index: int):
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.29
	trunk.height = 3.2
	trunk.radial_segments = 8
	decor_mesh(pos + Vector3.UP * 1.6, trunk, Color("#655044"))
	for tier in range(3):
		var crown := SphereMesh.new()
		crown.radial_segments = 10
		crown.rings = 5
		crown.radius = 1.65 - float(tier) * 0.35
		crown.height = 2.2
		var tint := Color("#526f49") if (index + tier) % 2 == 0 else Color("#6c8956")
		decor_mesh(pos + Vector3.UP * (3.0 + float(tier) * 0.9), crown, tint)

# Original procedural paving and facade study; not final licensed anime art.
func paving(center: Vector3, width: float, length: float):
	var tile := BoxMesh.new()
	tile.size = Vector3(0.46, 0.035, 0.70)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = tile
	var cols := int(width / 0.50)
	var rows := int(length / 0.74)
	batch.instance_count = cols * rows
	var rng := RandomNumberGenerator.new()
	rng.seed = 420
	for row in range(rows):
		for col in range(cols):
			var idx := row * cols + col
			var p := center + Vector3((col - (cols - 1) * 0.5) * 0.50, 0.0, (row - (rows - 1) * 0.5) * 0.74)
			batch.set_instance_transform(idx, Transform3D(Basis.IDENTITY, p))
			var shade := rng.randf_range(0.78, 1.0)
			batch.set_instance_color(idx, Color(shade, shade, shade))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color("#b6a38c")
	mat.roughness = 1.0
	node.material_override = mat
	add_child(node)

# Original architectural detail study, not final anime art.
# Visual-only trim avoids adding physics bodies to existing buildings.
func trim_box(pos: Vector3, dimensions: Vector3, color: Color):
	var shape := BoxMesh.new()
	shape.size = dimensions
	decor_mesh(pos, shape, color)

# Original provisional market dressing; no external assets.
func market_details():
	for side in [-1, 1]:
		for i in range(4):
			var x := float(side) * 5.7
			var z := -26.0 + float(i) * 10.0
			var cloth := Color("#9c5055") if i % 2 == 0 else Color("#527e89")
			block(Vector3(x, 0.48, z), Vector3(1.5, 0.96, 2.4), Color("#78563d"))
			trim_box(Vector3(x, 1.02, z), Vector3(1.7, 0.16, 2.6), Color("#c19a65"))
			for dz in [-1.1, 1.1]:
				for dx in [-0.65, 0.65]:
					trim_box(Vector3(x + dx, 1.65, z + dz), Vector3(0.09, 1.3, 0.09), Color("#594333"))
			for stripe in range(6):
				var tint := cloth if stripe % 2 == 0 else Color("#e6d4af")
				trim_box(Vector3(x, 2.34, z - 1.25 + float(stripe) * 0.5), Vector3(2.1, 0.10, 0.5), tint)
			for j in range(3):
				var basket := CylinderMesh.new()
				basket.top_radius = 0.23
				basket.bottom_radius = 0.17
				basket.height = 0.22
				basket.radial_segments = 8
				decor_mesh(Vector3(x, 1.21, z - 0.7 + float(j) * 0.7), basket, Color("#a47c49"))
				var fruit := SphereMesh.new()
				fruit.radius = 0.17
				fruit.height = 0.26
				fruit.radial_segments = 8
				fruit.rings = 4
				decor_mesh(Vector3(x, 1.36, z - 0.7 + float(j) * 0.7), fruit, Color("#b85e42") if j % 2 == 0 else Color("#80964d"))

func mansion_details():
	for side in [-1, 1]:
		var x := float(side) * 11.42
		for z in [43.0, 47.0, 51.0, 55.0, 61.0, 65.0, 69.0]:
			trim_box(Vector3(x, 3.1, z), Vector3(0.16, 2.1, 1.55), Color("#514d59"))
			trim_box(Vector3(x - side * 0.10, 3.1, z), Vector3(0.05, 1.8, 1.25), Color("#7796aa"))
			trim_box(Vector3(x - side * 0.15, 3.1, z), Vector3(0.05, 1.8, 0.09), Color("#e4d9c8"))
			trim_box(Vector3(x - side * 0.15, 3.1, z), Vector3(0.05, 0.09, 1.25), Color("#e4d9c8"))
			trim_box(Vector3(x - side * 0.15, 2.0, z), Vector3(0.45, 0.18, 1.85), Color("#e4d9c8"))
		for z in [49.0, 65.0]:
			var length := 16.0 if z == 49.0 else 12.0
			trim_box(Vector3(x, 4.8, z), Vector3(0.45, 0.28, length), Color("#e4d9c8"))
			trim_box(Vector3(x, 0.35, z), Vector3(0.25, 0.45, length), Color("#77717a"))
			var top := BoxMesh.new()
			top.size = Vector3(5.5, 0.35, length + 0.5)
			decor_mesh(Vector3(side * 14.0, 5.15, z), top, Color("#4d596b"))

func _ready():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	# Original procedural sky; no external art assets.
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#477db5")
	sky_material.sky_horizon_color = Color("#d5e4ed")
	sky_material.ground_bottom_color = Color("#7c806d")
	sky_material.ground_horizon_color = Color("#d5e4ed")
	var sky := Sky.new()
	sky.sky_material = sky_material
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#d5d8ee")
	e.ambient_light_energy = 0.7
	# Depth fog and color grading use GL Compatibility, not volumetric fog.
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color("#c4d2df")
	e.fog_depth_begin = 28.0
	e.fog_depth_end = 100.0
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.08
	e.adjustment_contrast = 1.05
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-55,-35,0)
	sun.shadow_enabled = true
	sun.light_color = Color("#fff0d6")
	sun.directional_shadow_max_distance = 55.0
	block(Vector3(0,-0.5,0),Vector3(48,1,64),Color("#b7a58b"))
	block(Vector3(0,-0.5,53),Vector3(48,1,44),Color("#87966d"))
	block(Vector3(0,0.03,51),Vector3(5,0.06,40),Color("#b7a58b"))
	# Temporary mansion courtyard greybox.
	for side in [-1,1]:
		block(Vector3(side*14,2.5,49),Vector3(5,5,16),Color("#c7c1b8"))
		block(Vector3(side*14,2.5,65),Vector3(5,5,12),Color("#c7c1b8"))
	for side in [-1,1]:
		block(Vector3(side*10,3,76),Vector3(8,6,5),Color("#b7b0a7"))
	mansion_details()
	# Provisional traversal layout for the road and Sanctuary.
	block(Vector3(0,-0.5,99),Vector3(48,1,50),Color("#87966d"))
	block(Vector3(0,0.03,99),Vector3(5,0.06,48),Color("#b7a58b"))
	for side in [-1,1]:
		for z in [88, 100, 112]:
			block(Vector3(side*9,1.5,z),Vector3(4,3,4),Color("#b7b0a7"))
	for i in range(7):
		for side in [-1,1]:
			var x: float = side * 12.0
			var z: float = i * 8.0 - 24.0
			block(Vector3(x,2.5,z),Vector3(7,5,6),Color("#d8c6a7"))
			roof(Vector3(x,5,z))
			for dz in [-1.9,1.9]:
				block(Vector3(x-side*3.53,3.6,z+dz),Vector3(0.12,1.25,1.1),Color("#513f37"))
				block(Vector3(x-side*3.61,3.6,z+dz),Vector3(0.04,0.95,0.8),Color("#7895a1"))
			for h in [0.4,2.5,4.8]:
				block(Vector3(x-side*3.54,h,z),Vector3(0.12,0.16,6),Color("#70503b"))
			block(Vector3(x-side*3.55,1.2,z),Vector3(0.1,2.4,1.3),Color("#594539"))
	market_details()
	paving(Vector3(0, 0.025, 0), 6.0, 60.0)
	paving(Vector3(0, 0.085, 51), 4.5, 39.0)
	paving(Vector3(0, 0.085, 99), 4.5, 47.0)
	for i in range(targets.size()):
		var marker := Label3D.new()
		marker.text = ["Mercado · Emilia", "Guardia · Reinhard", "Casa de botín", "Salida de Lugunica", "Mansión · Rem", "Jardín · Ram", "Bosque · investigación", "Camino · Emilia", "Santuario · Garfiel", "Santuario · entrada de la tumba", "Prueba · recuerdo", "Santuario · Emilia", "Prueba · decisión"][i]
		marker.position = targets[i] + Vector3.UP * 2.5
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.font_size = 48
		marker.outline_size = 10
		add_child(marker)
		markers.append(marker)
	for i in range(12):
		var z := float(i) * 4.5 - 27.0
		for side in [-1, 1]:
			var x := float(side) * 8.0
			block(Vector3(x,0.12,z),Vector3(1.8,0.24,3.8),Color("#c9bba4"))
			if i % 3 == 0:
				block(Vector3(x,1.4,z),Vector3(0.15,2.8,0.15),Color("#493b35"))
				block(Vector3(x,2.8,z),Vector3(0.45,0.5,0.45),Color("#e8b76b"))
	# Decorative original environment meshes, without extra physics bodies.
	for side in [-1, 1]:
		for i in range(12):
			var z := 37.0 + float(i) * 7.0
			var x := float(side) * (19.0 + sin(float(i) * 2.1) * 1.5)
			decor_tree(Vector3(x, 0, z), i)
	player = CharacterBody3D.new()
	add_child(player)
	player.position = spawn
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.6
	capsule.radius = 0.35
	col.shape = capsule
	player.add_child(col)
	var mesh := MeshInstance3D.new()
	var visual := CapsuleMesh.new()
	visual.height = 1.6
	visual.radius = 0.35
	mesh.mesh = visual
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#e6a45e")
	mesh.material_override = mat
	player.add_child(mesh)
	pursuer = CharacterBody3D.new()
	add_child(pursuer)
	var enemy_collision := CollisionShape3D.new()
	var enemy_capsule := CapsuleShape3D.new()
	enemy_capsule.radius = 0.35
	enemy_capsule.height = 1.6
	enemy_collision.shape = enemy_capsule
	pursuer.add_child(enemy_collision)
	pursuer.collision_layer = 2
	pursuer.collision_mask = 1
	player.collision_mask = 3
	var threat := Label3D.new()
	threat_label = threat
	threat.text = "ELSA · amenaza provisional"
	threat.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	threat.modulate = Color("#ff8394")
	threat.font_size = 48
	pursuer.add_child(threat)
	threat.position.y = 1.3
	# Original procedural threat indicator, not a character model.
	threat_visual = MeshInstance3D.new()
	var threat_mesh := CapsuleMesh.new()
	threat_mesh.height = 1.6
	threat_mesh.radius = 0.35
	threat_visual.mesh = threat_mesh
	threat_material = StandardMaterial3D.new()
	threat_material.albedo_color = Color("#783d52")
	threat_visual.material_override = threat_material
	pursuer.add_child(threat_visual)
	pursuer.hide()
	pursuer.collision_layer = 0
	load_progress()
	player.position = checkpoint_positions[objective]
	if route == "IF: huida": player.position = spawn
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.near = 0.08
	camera_probe.radius = 0.28
	var layer := CanvasLayer.new()
	add_child(layer)
	status = Label.new()
	layer.add_child(status)
	status.position = Vector2(20,20)
	status.add_theme_color_override("font_outline_color", Color("#20202a"))
	status.add_theme_constant_override("outline_size", 5)
	status.add_theme_font_size_override("font_size",16)
	health_bar = make_meter(layer, Vector2(20, 205), Color("#b84b59"))
	stamina_bar = make_meter(layer, Vector2(20, 230), Color("#71a991"))
	hunger_bar = make_meter(layer, Vector2(20, 255), Color("#d4a34f"))
	hydration_bar = make_meter(layer, Vector2(20, 280), Color("#579cc4"))
	pause_panel = PanelContainer.new()
	layer.add_child(pause_panel)
	pause_panel.position = Vector2(420, 220)
	pause_panel.custom_minimum_size = Vector2(400, 200)
	var menu := VBoxContainer.new()
	pause_panel.add_child(menu)
	var heading := Label.new()
	heading.text = "Crónicas del retorno — Pausa"
	menu.add_child(heading)
	for caption in ["Continuar", "Reiniciar historia", "Salir"]:
		var button := Button.new()
		button.text = caption
		menu.add_child(button)
		if caption == "Continuar": button.pressed.connect(toggle_pause)
		elif caption == "Reiniciar historia": button.pressed.connect(reset_story)
		else: button.pressed.connect(get_tree().quit)
	pause_panel.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	update_status()
func make_meter(layer: CanvasLayer, pos: Vector2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	layer.add_child(bar)
	bar.position = pos
	bar.size = Vector2(220, 18)
	bar.max_value = 100
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	return bar
func toggle_pause():
	paused = not paused
	pause_panel.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
func reset_story():
	memories = 0
	forest_memory = false
	objective = 0
	helped = false
	route = "canon"
	danger = false
	pursuer.hide()
	pursuer.collision_layer = 0
	health = 100.0
	stamina = 100.0
	hunger = 100.0
	hydration = 100.0
	ration_count = 2
	water_count = 2
	reset_transient_combat_state()
	player.position = spawn
	player.velocity = Vector3.ZERO
	hint = ""
	dialogue_timer = 0.0
	save_progress()
	toggle_pause()

func update_status():
	var lines := ["Busca a Emilia en el mercado (-6, -5).","Busca ayuda de Reinhard (7, -13).","Investiga la casa de botín (0, -23).","Ve a la salida de Lugunica.","Habla con Rem en el patio.","Busca a Ram en el jardín.","Investiga el lindero del bosque.","Reúnete con Emilia en la salida norte del patio.","Cruza el camino y habla con Garfiel.","Investiga la entrada de la tumba.","Entra en la prueba del recuerdo.", "Busca a Emilia y comparte lo aprendido.", "Regresa a la tumba y toma una decisión.", "Fin del capítulo provisional del Santuario."]
	status.text = "RE:ZERO | Crónicas del retorno — prototipo técnico\n" + lines[objective] + "\nWASD: mover | Ratón: cámara | E: interactuar | Esc: pausa\nRecuerdos: " + str(memories) + " | Ruta: " + route + "\n" + hint
func _unhandled_input(event):
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch-event.relative.y*0.003,-0.9,0.3)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			toggle_pause()
			return
		if paused: return
		if event.keycode == KEY_Q:
			if use_ration(): hint = "Consumiste una ración. Administra las provisiones durante el viaje."
			else: hint = "No tienes raciones o no las necesitas ahora."
			return
		if event.keycode == KEY_R:
			if drink_water(): hint = "Bebiste agua. La hidratación se ha recuperado."
			else: hint = "No tienes agua o no la necesitas ahora."
			return
		if event.keycode == KEY_T:
			if prepare_field_treatment(): hint = "Preparaste un tratamiento de campo: +20 salud, +18 hambre y +22 hidratación. Coste: 1 ración y 1 agua."
			elif danger: hint = "No puedes preparar suministros mientras una amenaza te persigue."
			elif health >= 100.0: hint = "No necesitas tratamiento: tu salud está completa."
			else: hint = "Necesitas al menos una ración y una unidad de agua."
			return
		if event.keycode == KEY_F and danger and enemy_stagger_time > 0.0:
			var counter_distance := player.position.distance_to(pursuer.position)
			if resolve_stagger_counter(counter_distance):
				var retreat := (pursuer.position - player.position).normalized()
				pursuer.position += retreat * 2.0
			return
		if event.keycode == KEY_F and objective == 12 and not danger and route == "canon" and player.position.distance_to(targets[12]) < 3.0:
			route = "IF: soledad"
			objective = 13
			save_progress()
			return
		if event.keycode == KEY_E and not danger and objective < targets.size() and not route.begins_with("IF:"):
			var target := targets[objective]
			if Vector2(player.position.x-target.x,player.position.z-target.z).length() < 3:
				if objective == 0:
					dialogue = "Emilia: Me han robado una insignia. ¿Has visto a una chica rubia?"
					dialogue_timer = 7.0
					objective = 1 if memories > 0 else 2
				elif objective == 1:
					helped = true
					dialogue = "Reinhard: Si alguien está en peligro, acudiré contigo."
					dialogue_timer = 7.0
					objective = 2
				elif objective == 2:
					start_pursuit()
				elif objective == 3:
					rest_at_safe_haven()
					objective = 4
					dialogue = "Emilia: Ven conmigo. En la mansión podrás descansar."
					dialogue_timer = 7.0
					hint = ""
				elif objective == 4:
					objective = 5
					dialogue = "Rem: Si conoces el peligro del bosque, regresaré contigo." if forest_memory else "Rem: No conozco tus intenciones. Procura no causar problemas."
					dialogue_timer = 7.0
				elif objective == 5:
					objective = 6
					dialogue = "Ram: Si vas al bosque, presta atención a lo que te rodea."
					dialogue_timer = 7.0
				elif objective == 6:
					if forest_memory:
						objective = 7
						dialogue = "Rem: Gracias por advertirme. Regresemos antes de que oscurezca."
						dialogue_timer = 8.0
						hint = "Ruta de rescate provisional completada."
					else:
						danger = true
						pursuit_time = 0.0
						attack_clock = 0.0
						attack_windup = false
						pursuer.position = targets[6] + Vector3(0,1,3)
						threat_label.text = "ULGARM · amenaza provisional"
						pursuer.show()
						pursuer.collision_layer = 2
						hint = "Una bestia te acecha. Regresa al patio."
				elif objective == 7:
					rest_at_safe_haven()
					objective = 8
					dialogue = "Emilia: Hay personas que necesitan nuestra ayuda en el Santuario. Vayamos juntos."
					dialogue_timer = 8.0
					hint = "Camino al Santuario: escenario provisional."
				elif objective == 8:
					objective = 9
					dialogue = "Garfiel: Antes de seguir, tendrás que entender por qué nadie puede salir."
					dialogue_timer = 8.0
					hint = "Investiga la barrera desde la tumba."
				elif objective == 9:
					objective = 10
					dialogue = "Subaru: No puedo resolver esto solo. Primero debo comprender las reglas de este lugar."
					dialogue_timer = 8.0
					hint = "La prueba comienza al oeste de la tumba."
				elif objective == 10:
					objective = 11
					dialogue = "Subaru: No puedo cambiar mi pasado, pero sí lo que haga a partir de ahora."
					dialogue_timer = 9.0
					hint = "Comparte tu descubrimiento con Emilia."
				elif objective == 11:
					objective = 12
					dialogue = "Emilia: No necesito que decidas por mí. Necesito que confíes en que puedo intentarlo."
					dialogue_timer = 9.0
					hint = "E: confiar en Emilia. F: asumir la prueba solo (ruta IF)."
				elif objective == 12:
					objective = 13
					dialogue = "Subaru: Esta vez no voy a cargar con todo yo solo."
					dialogue_timer = 9.0
					hint = "Capítulo provisional completado: elegiste cooperar."
				save_progress()
				update_status()
	if event is InputEventMouseButton and event.pressed and not paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _physics_process(delta):
	if paused: return
	advance_survival(delta, Input.is_physical_key_pressed(KEY_SHIFT), Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_D))
	# Resolve lethal survival depletion before movement or HUD updates.
	if should_return_from_noncombat_death():
		return_by_death()
		return
	health_bar.value = health
	stamina_bar.value = stamina
	hunger_bar.value = hunger
	hydration_bar.value = hydration
	dialogue_timer = maxf(0.0, dialogue_timer - delta)
	var direction := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): direction.z -= 1
	if Input.is_physical_key_pressed(KEY_S): direction.z += 1
	if Input.is_physical_key_pressed(KEY_A): direction.x -= 1
	if Input.is_physical_key_pressed(KEY_D): direction.x += 1
	direction = direction.normalized().rotated(Vector3.UP,yaw)
	if stamina <= 1.0: sprint_locked = true
	if stamina >= 25.0: sprint_locked = false
	guarding = Input.is_physical_key_pressed(KEY_C) and direction.length() > 0.1
	var sprint := Input.is_physical_key_pressed(KEY_SHIFT) and not sprint_locked and not guarding and direction.length() > 0.1
	var speed := (8.0 if sprint else 4.5) * survival_movement_multiplier() * stamina_movement_multiplier() * health_movement_multiplier()
	if guarding: speed *= 0.65
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	dodge_time = maxf(0.0, dodge_time - delta)
	var dodge_pressed := Input.is_physical_key_pressed(KEY_ALT)
	if dodge_pressed and not dodge_held and dodge_cooldown <= 0.0 and stamina >= 25.0 and direction.length() > 0.1:
		dodge_time = 0.24
		dodge_cooldown = 0.8
		dodge_direction = direction
		if not consume_stamina(25.0):
			dodge_time = 0.0
			dodge_cooldown = 0.0
		else:
			recovery_delay = 0.8
	dodge_held = dodge_pressed
	if dodge_time > 0.0:
		direction = dodge_direction
		speed = 11.0
	if danger:
		advance_enemy_stagger(delta)
		threat_material.albedo_color = Color("#6fc5d5") if enemy_stagger_time > 0.0 else (Color("#ff9b42") if attack_windup else Color("#783d52"))
		pursuit_time += delta
		var diff := player.position - pursuer.position
		diff.y = 0.0
		var distance := diff.length()
		attack_clock = maxf(0.0, attack_clock - delta)
		if enemy_stagger_time > 0.0:
			attack_windup = false
			pursuer.velocity = Vector3.ZERO
		elif attack_windup:
			pursuer.velocity = Vector3.ZERO
			if attack_clock <= 0.0:
				attack_windup = false
				attack_clock = 1.15
				last_attack_hit = resolve_incoming_attack(distance)
		elif distance < 2.0 and attack_clock <= 0.0:
			attack_windup = true
			attack_clock = 0.65
			pursuer.velocity = Vector3.ZERO
			hint = "¡Ataque inminente! Esquiva o aléjate."
		elif attack_clock <= 0.0:
			enemy_heading = diff.normalized()
			var enemy_speed := 4.8 if objective == 6 else 5.5
			# Steer around static obstacles using short horizontal probes.
			for angle in [0.0, 0.65, -0.65, 1.3, -1.3]:
				var candidate := enemy_heading.rotated(Vector3.UP, float(angle))
				var probe := PhysicsRayQueryParameters3D.create(pursuer.position, pursuer.position + candidate * 1.5, 1, [pursuer.get_rid(), player.get_rid()])
				if get_world_3d().direct_space_state.intersect_ray(probe).is_empty():
					enemy_heading = candidate
					break
			pursuer.velocity = enemy_heading * enemy_speed
		else:
			pursuer.velocity = Vector3.ZERO
		pursuer.move_and_slide()
		if health <= 0.0:
			if objective == 6: forest_memory = true
			return_by_death()
		if danger and objective == 6 and player.position.z < 46.0:
			danger = false
			pursuer.hide()
			pursuer.collision_layer = 0
			forest_memory = true
			objective = 4
			hint = "Advierte a Rem sobre la bestia."
			save_progress()
		if danger and objective == 2 and helped and pursuit_time > 8.0 and distance > 3.0:
			safe_time += delta
			if safe_time >= 2.0:
				danger = false
				pursuer.hide()
				pursuer.collision_layer = 0
				objective = 3
				dialogue = "Reinhard: Estás a salvo. Yo me encargo."
				dialogue_timer = 8.0
				hint = "Incidente resuelto."
				save_progress()
		elif danger:
			safe_time = 0.0
		if danger and objective == 2 and not helped and pursuit_time > 12.0 and player.position.z > 5.0:
			danger = false
			pursuer.hide()
			pursuer.collision_layer = 0
			route = "IF: huida"
			objective = 3
			hint = "Ruta IF: abandonaste la capital sin recuperar la insignia."
			save_progress()
		if danger and health <= 0.0:
			return_by_death()
	if sprint and dodge_time <= 0.0:
		consume_stamina(25.0 * sprint_stamina_cost_multiplier() * health_stamina_cost_multiplier() * delta)
		recovery_delay = 0.8
	else:
		recovery_delay = maxf(0.0, recovery_delay - delta)
		if recovery_delay <= 0.0 and dodge_time <= 0.0:
			recover_stamina(stamina_recovery_rate(not direction.is_zero_approx(), guarding) * health_stamina_recovery_multiplier() * delta)
	var desired_horizontal := direction * speed
	var steering := 60.0 if dodge_time > 0.0 else 28.0
	var horizontal := steer_horizontal_velocity(Vector3(player.velocity.x, 0.0, player.velocity.z), desired_horizontal, delta, player.is_on_floor(), steering)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.z
	var jump_pressed := consume_jump_press(Input.is_physical_key_pressed(KEY_SPACE))
	if update_jump_window(delta, player.is_on_floor(), jump_pressed):
		player.velocity.y = 4.2
	for i in range(markers.size()):
		markers[i].visible = i == objective and not route.begins_with("IF:")
	update_status()
	if route.begins_with("IF:"): status.text = "RE:ZERO | Final alternativo: " + route.trim_prefix("IF: ") + "\nReinicia la historia desde el menú de pausa."
	status.text += "\nResistencia: " + str(int(stamina)) + "% | Shift: correr | Espacio: saltar"
	status.text += "\nSalud: " + str(int(health)) + "% | Alt: esquivar | C: cubrirse"
	status.text += "\nHambre: " + str(int(hunger)) + "% (" + str(ration_count) + " raciones) | Sed: " + str(int(hydration)) + "% (" + str(water_count) + " aguas)"
	status.text += "\nQ: comer | R: beber | T: tratamiento de campo (1 ración + 1 agua)"
	if dialogue_timer > 0.0:
		status.text += "\n\n" + dialogue
	if not player.is_on_floor(): player.velocity.y -= 9.8 * delta
	player.move_and_slide()
	if player.position.y < -10:
		if objective == 6 and danger: forest_memory = true
		return_by_death()
	var offset := Vector3(0,0,5).rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)
	var origin := player.position + Vector3.UP * 0.7
	var desired := player.position + Vector3.UP * 1.6 + offset
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = camera_probe
	query.transform = Transform3D(Basis.IDENTITY, origin)
	query.motion = desired - origin
	query.collision_mask = 1
	query.exclude = [player.get_rid(), pursuer.get_rid()]
	var space := get_world_3d().direct_space_state
	var fractions := space.cast_motion(query)
	var safe_fraction := fractions[0] if fractions.size() == 2 else 0.0
	# A ray also catches walls overlapping the initial sphere.
	var ray := PhysicsRayQueryParameters3D.create(origin, desired, 1, query.exclude)
	ray.hit_from_inside = true
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		safe_fraction = minf(safe_fraction, origin.distance_to(hit.position) / origin.distance_to(desired))
	var target_fraction := clampf(safe_fraction - 0.015, 0.0, 1.0) if safe_fraction < 1.0 else 1.0
	camera_fraction = minf(target_fraction, move_toward(camera_fraction, target_fraction, delta * 2.5))
	camera.position = origin.lerp(desired, camera_fraction)
	if camera.position.distance_squared_to(origin) > 0.0001:
		camera.look_at(origin)
