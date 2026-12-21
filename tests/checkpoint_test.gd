extends SceneTree

const Game = preload("res://main.gd")

func _initialize() -> void:
	var game = Game.new()
	game.save_path = "user://checkpoint_test.save"
	game.memories = 2
	game.objective = 2
	game.helped = true
	game.route = "canon"
	game.forest_memory = false
	game.save_progress()
	assert(game.read_checkpoint(game.save_path).get("objective", -1) == 2)

	game.objective = 3
	game.save_progress()
	assert(game.read_checkpoint(game.save_path).get("objective", -1) == 3)
	assert(game.read_checkpoint(game.save_path + ".bak").get("objective", -1) == 2)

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

	for path in [game.save_path, game.save_path + ".bak", game.save_path + ".tmp", invalid_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game.free()
	print("Checkpoint tests passed: write, backup, validation and recovery.")
	quit(0)
