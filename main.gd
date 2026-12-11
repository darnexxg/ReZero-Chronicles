extends Node3D
var player: CharacterBody3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.2
var status: Label
var spawn := Vector3(0, 1, 8)
var memories := 0
var objective := 0
var targets: Array[Vector3] = [Vector3(-6,0,-5),Vector3(7,0,-13),Vector3(0,0,-23)]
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
func _ready():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#a6c5df")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#d5d8ee")
	e.ambient_light_energy = 0.7
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-55,-35,0)
	sun.shadow_enabled = true
	block(Vector3(0,-0.5,0),Vector3(48,1,64),Color("#b7a58b"))
	for i in range(7):
		for side in [-1,1]:
			var x: float = side * 12.0
			var z: float = i * 8.0 - 24.0
			block(Vector3(x,2.5,z),Vector3(7,5,6),Color("#d8c6a7"))
			block(Vector3(x,5.2,z),Vector3(7.6,0.5,6.6),Color("#794c46"))
			block(Vector3(x-side*3.55,1.2,z),Vector3(0.1,2.4,1.3),Color("#594539"))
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
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	status = Label.new()
	layer.add_child(status)
	status.position = Vector2(20,20)
	status.add_theme_font_size_override("font_size",22)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	update_status()
func update_status():
	var lines := ["Busca a Emilia en el mercado (-6, -5).","Busca ayuda de Reinhard (7, -13).","Investiga la casa de botín (0, -23).","Prueba técnica completada."]
	status.text = "RE:ZERO | Lugunica — prototipo técnico\n" + lines[objective] + "\nWASD: mover | Ratón: cámara | E: interactuar | Esc: liberar ratón\nRecuerdos: " + str(memories)
func _unhandled_input(event):
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch-event.relative.y*0.003,-0.9,0.3)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.keycode == KEY_E and objective < targets.size():
			var target := targets[objective]
			if Vector2(player.position.x-target.x,player.position.z-target.z).length() < 3:
				if objective == 2 and memories == 0:
					memories += 1
					objective = 0
					player.position = spawn
				else:
					objective += 1
				update_status()
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _physics_process(delta):
	var direction := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): direction.z -= 1
	if Input.is_physical_key_pressed(KEY_S): direction.z += 1
	if Input.is_physical_key_pressed(KEY_A): direction.x -= 1
	if Input.is_physical_key_pressed(KEY_D): direction.x += 1
	direction = direction.normalized().rotated(Vector3.UP,yaw)
	player.velocity.x = direction.x * 5
	player.velocity.z = direction.z * 5
	if not player.is_on_floor(): player.velocity.y -= 9.8 * delta
	player.move_and_slide()
	if player.position.y < -10: player.position = spawn
	var offset := Vector3(0,0,5).rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)
	camera.position = player.position + Vector3.UP*1.6 + offset
	camera.look_at(player.position + Vector3.UP*0.7)
