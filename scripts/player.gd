extends CharacterBody3D

const SPEED := 5.0
const GRAVITY := 18.0

var local_control := false
var network_position := Vector3.ZERO
var network_rotation := 0.0
var touch_direction := Vector2.ZERO
var sync_timer := 0.0

func _ready() -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.55
	capsule.height = 1.8
	var mesh := MeshInstance3D.new()
	mesh.mesh = capsule
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.75, 1.0) if name.ends_with("1") else Color(1.0, 0.45, 0.18)
	mat.metallic = 0.25
	mesh.material_override = mat
	mesh.position.y = 0.9
	add_child(mesh)

	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.55
	shape.height = 1.8
	collision.shape = shape
	collision.position.y = 0.9
	add_child(collision)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 9, 10)
	camera.rotation_degrees = Vector3(-38, 0, 0)
	camera.current = false
	add_child(camera)

func set_local_control(value: bool) -> void:
	local_control = value
	if value:
		var camera := get_node_or_null("Camera3D")
		if camera:
			camera.current = true

func _physics_process(delta: float) -> void:
	if local_control:
		var input_dir := Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
		) + touch_direction
		input_dir = input_dir.limit_length(1.0)
		velocity.x = input_dir.x * SPEED
		velocity.z = input_dir.y * SPEED
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = 0
		move_and_slide()
		sync_timer += delta
		if sync_timer >= 0.05 and multiplayer.multiplayer_peer != null:
			sync_timer = 0.0
			rpc_unreliable("receive_position", global_position, rotation.y)
	else:
		global_position = global_position.lerp(network_position, 12.0 * delta)
		rotation.y = lerp_angle(rotation.y, network_rotation, 12.0 * delta)

@rpc("any_peer", "unreliable")
func receive_position(pos: Vector3, rot: float) -> void:
	if not is_multiplayer_authority():
		network_position = pos
		network_rotation = rot

func set_touch_direction(direction: Vector2) -> void:
	touch_direction = direction
