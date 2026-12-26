extends Node3D

const PLAYER_SCENE = preload("res://scenes/player.tscn")
const PORT := 24567
const MAX_PLAYERS := 2

var players: Dictionary = {}
var status_label: Label
var address_input: LineEdit

func _ready() -> void:
	_build_arena()
	_build_menu()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _build_arena() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.055, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.9)
	env.ambient_light_energy = 0.8
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -25, 0)
	sun.light_energy = 1.4
	add_child(sun)

	var floor := MeshInstance3D.new()
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(24, 1, 24)
	floor.mesh = floor_mesh
	floor.position.y = -0.5
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.10, 0.16, 0.24)
	floor_mat.metallic = 0.25
	floor_mat.roughness = 0.7
	floor.material_override = floor_mat
	add_child(floor)

	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(24, 1, 24)
	floor_shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(floor_shape)
	add_child(floor_body)

	for i in range(4):
		var wall := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(24, 2, 0.5) if i < 2 else Vector3(0.5, 2, 24)
		wall.mesh = mesh
		wall.position = [Vector3(0, 1, -12), Vector3(0, 1, 12), Vector3(-12, 1, 0), Vector3(12, 1, 0)][i]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.12, 0.32, 0.55)
		wall.material_override = mat
		add_child(wall)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var collision := BoxShape3D.new()
		collision.size = mesh.size
		shape.shape = collision
		body.position = wall.position
		body.add_child(shape)
		add_child(body)

func _build_menu() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	panel.custom_minimum_size = Vector2(330, 0)
	layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var title := Label.new()
	title.text = "3D WI-FI ARENA"
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)

	address_input = LineEdit.new()
	address_input.placeholder_text = "Do‘stingiz IP manzili"
	address_input.text = "192.168.1.10"
	column.add_child(address_input)

	var host_button := Button.new()
	host_button.text = "Xona yaratish"
	host_button.pressed.connect(_host_game)
	column.add_child(host_button)

	var join_button := Button.new()
	join_button.text = "Xonaga qo‘shilish"
	join_button.pressed.connect(_join_game)
	column.add_child(join_button)

	status_label = Label.new()
	status_label.text = "Bir xil Wi-Fi tarmog‘iga ulaning."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status_label)

	var help := Label.new()
	help.text = "Boshqaruv: WASD yoki ekrandagi yo‘nalish tugmalari."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(help)

	var controls := GridContainer.new()
	controls.columns = 3
	controls.add_theme_constant_override("h_separation", 6)
	controls.add_theme_constant_override("v_separation", 6)
	column.add_child(controls)
	_add_move_button(controls, "↑", Vector2(0, -1))
	_add_move_button(controls, "←", Vector2(-1, 0))
	_add_move_button(controls, "↓", Vector2(0, 1))
	_add_move_button(controls, "→", Vector2(1, 0))

func _add_move_button(parent: GridContainer, label_text: String, direction: Vector2) -> void:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(72, 54)
	button.button_down.connect(func(): _set_touch_direction(direction))
	button.button_up.connect(func(): _set_touch_direction(Vector2.ZERO))
	parent.add_child(button)

func _set_touch_direction(direction: Vector2) -> void:
	var local_id := multiplayer.get_unique_id()
	if players.has(local_id):
		players[local_id].set_touch_direction(direction)

func _host_game() -> void:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(PORT, MAX_PLAYERS - 1)
	if error != OK:
		status_label.text = "Xona yaratilmadi. Qayta urinib ko‘ring."
		return
	multiplayer.multiplayer_peer = peer
	status_label.text = "Xona yaratildi! Do‘stingiz shu Wi-Fi orqali IP manzilingiz bilan kirsin."
	spawn_player(1)

func _join_game() -> void:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address_input.text.strip_edges(), PORT)
	if error != OK:
		status_label.text = "Manzil yoki ulanish xato."
		return
	multiplayer.multiplayer_peer = peer
	status_label.text = "Xonaga ulanmoqda..."

func _on_connected() -> void:
	status_label.text = "Ulandingiz! O‘yin boshlanmoqda."
	rpc_id(1, "request_spawn")

func _on_connection_failed() -> void:
	status_label.text = "Ulanib bo‘lmadi. IP va Wi-Fi ni tekshiring."

func _on_server_disconnected() -> void:
	status_label.text = "Xona bilan aloqa uzildi."

func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		rpc("spawn_player", id)

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)

@rpc("any_peer", "reliable")
func request_spawn() -> void:
	if multiplayer.is_server():
		var id := multiplayer.get_remote_sender_id()
		if players.size() < MAX_PLAYERS:
			rpc("spawn_player", id)

@rpc("authority", "call_local", "reliable")
func spawn_player(id: int) -> void:
	if players.has(id):
		return
	var player = PLAYER_SCENE.instantiate()
	player.name = "Player_%s" % id
	player.set_multiplayer_authority(id)
	add_child(player)
	player.position = Vector3(-3, 0.2, 0) if id == 1 else Vector3(3, 0.2, 0)
	players[id] = player
	if id == multiplayer.get_unique_id():
		player.set_local_control(true)
