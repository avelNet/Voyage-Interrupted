extends CharacterBody3D

const WALK_SPEED := 5.2
const RUN_SPEED := 7.1
const LOOK_SPEED := 0.0024
const COAT_COLORS := [Color("#f0b13d"), Color("#518fce"), Color("#d66b4c"), Color("#54a382")]

var eye: Camera3D
var body: Node3D
var limbs: Array[Node3D] = []
var walking_phase := 0.0
var movement_blend := 0.0
var gesture := 0.0
var remote_position := Vector3.ZERO
var remote_yaw := 0.0
var remote_pace := 0.0
var is_local := false

func prepare(peer_id: int, local: bool, slot: int) -> void:
	is_local = local
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.72
	collision.shape = capsule
	collision.position.y = 0.87
	collision_layer = 0
	collision_mask = 1 if local else 0
	add_child(collision)
	floor_snap_length = 0.36
	floor_max_angle = deg_to_rad(37.0)

	if local:
		eye = Camera3D.new()
		eye.position.y = 1.62
		eye.fov = 79
		eye.near = 0.035
		add_child(eye)
		eye.current = true
	else:
		_make_body(COAT_COLORS[slot % COAT_COLORS.size()])
		var tag := Label3D.new()
		tag.text = "CAPTAIN" if peer_id == 1 else "CREW %d" % (slot + 1)
		tag.font_size = 38
		tag.pixel_size = 0.004
		tag.outline_size = 8
		tag.modulate = Color("#ebf3f6")
		tag.position.y = 2.18
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(tag)

func reset_at(point: Vector3) -> void:
	position = point
	remote_position = point
	rotation.y = 0.0
	remote_yaw = 0.0
	remote_pace = 0.0
	velocity = Vector3.ZERO
	gesture = 0.0
	movement_blend = 0.0
	if is_local:
		eye.rotation.x = 0.0

func look(relative: Vector2) -> void:
	rotation.y = wrapf(rotation.y - relative.x * LOOK_SPEED, -PI, PI)
	eye.rotation.x = clampf(eye.rotation.x - relative.y * LOOK_SPEED, -1.43, 1.43)

func move_local(input: Vector2, sprint: bool, delta: float) -> void:
	var heading := basis * Vector3(input.x, 0, input.y)
	var speed := RUN_SPEED if sprint else WALK_SPEED
	velocity.x = move_toward(velocity.x, heading.x * speed, 32.0 * delta)
	velocity.z = move_toward(velocity.z, heading.z * speed, 32.0 * delta)
	velocity.y = -0.8 if is_on_floor() else maxf(-22.0, velocity.y - 22.0 * delta)
	move_and_slide()

func pace() -> float:
	return Vector2(velocity.x, velocity.z).length() / RUN_SPEED

func animate_remote(delta: float) -> void:
	var weight := 1.0 - exp(-17.0 * delta)
	position = position.lerp(remote_position, weight)
	rotation.y = lerp_angle(rotation.y, remote_yaw, weight)
	movement_blend = move_toward(movement_blend, remote_pace, delta * 6.0)
	walking_phase += delta * lerpf(5.8, 12.0, movement_blend)
	var swing := sin(walking_phase) * movement_blend * 0.75
	gesture = maxf(0.0, gesture - delta)
	var reach := sin((1.0 - gesture) * PI) if gesture > 0.0 else 0.0
	limbs[0].rotation.x = swing
	limbs[1].rotation.x = -swing
	limbs[2].rotation.x = -swing
	limbs[3].rotation.x = swing - reach * 1.15
	body.position.y = absf(sin(walking_phase)) * movement_blend * 0.045
	body.rotation.z = sin(walking_phase) * movement_blend * 0.035

func _make_body(coat: Color) -> void:
	body = Node3D.new()
	add_child(body)
	var trouser := Color("#263446")
	var boot := Color("#15202a")
	var skin := Color("#da9f78")
	_part(body, Vector3(0.61, 0.56, 0.35), Vector3(0, 1.19, 0), coat)
	_part(body, Vector3(0.49, 0.20, 0.32), Vector3(0, 0.86, 0.01), coat.darkened(0.13))
	_part(body, Vector3(0.43, 0.43, 0.41), Vector3(0, 1.68, 0), coat.darkened(0.12))
	_part(body, Vector3(0.29, 0.24, 0.09), Vector3(0, 1.66, -0.19), skin)
	_part(body, Vector3(0.31, 0.05, 0.03), Vector3(0, 1.31, -0.184), Color("#d2d9ce"))
	for side in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.14, 0.8, 0)
		body.add_child(leg)
		limbs.append(leg)
		_part(leg, Vector3(0.22, 0.63, 0.23), Vector3(0, -0.33, 0), trouser)
		_part(leg, Vector3(0.24, 0.16, 0.34), Vector3(0, -0.71, -0.055), boot)
	for side in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.38, 1.39, 0)
		body.add_child(arm)
		limbs.append(arm)
		_part(arm, Vector3(0.17, 0.48, 0.20), Vector3(0, -0.19, 0), coat)
		_part(arm, Vector3(0.15, 0.14, 0.16), Vector3(0, -0.47, 0), skin)

func _part(parent: Node3D, size: Vector3, offset: Vector3, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	instance.mesh = cube
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	instance.material_override = material
	instance.position = offset
	parent.add_child(instance)
