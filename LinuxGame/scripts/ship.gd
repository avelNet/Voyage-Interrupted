extends Node3D

const UPPER := 4.0
const MUSTER := Vector3(-5.2, UPPER, -14.3)
const PUMP := Vector3(10.1, 0, 6.6)
const SPAWNS := [Vector3(-2.6, 0.08, 12), Vector3(-0.85, 0.08, 12),
	Vector3(0.85, 0.08, 12), Vector3(2.6, 0.08, 12)]

var gate: Node3D
var water: MeshInstance3D
var gate_indicator: MeshInstance3D
var pump_indicator: MeshInstance3D
var emergency: Array[OmniLight3D] = []
var palette := {}

func _ready() -> void:
	_add_environment()
	_build_lower()
	_build_upper()
	_build_fittings()
	set_flood(false, -0.20, false, false)

func set_flood(active: bool, height: float, sealed: bool, pump_used: bool) -> void:
	water.visible = active
	water.position.y = height
	if gate.visible == sealed and pump_indicator.material_override == _material("pump_done" if pump_used else "mint", Color("#47c59d") if pump_used else Color("#68d8c5"), 1.0):
		return
	gate.visible = sealed
	for child in gate.get_children():
		if child is StaticBody3D:
			child.collision_layer = 1 if sealed else 0
	gate_indicator.material_override = _material("red" if sealed else "mint", Color("#ff5b39") if sealed else Color("#68d8c5"), 1.0)
	pump_indicator.material_override = _material("pump_done" if pump_used else "mint", Color("#47c59d") if pump_used else Color("#68d8c5"), 1.0)
	for light in emergency:
		light.light_energy = 3.1 if sealed else 0.18

func _add_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#101f32")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a6bfd8")
	env.ambient_light_energy = 0.71
	env.fog_enabled = true
	env.fog_light_color = Color("#29465a")
	env.fog_density = 0.011
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, -34, 0)
	moon.light_color = Color("#abc7ee")
	moon.light_energy = 0.72
	add_child(moon)

func _build_lower() -> void:
	var floor := Color("#273c48")
	var hull := Color("#192d39")
	var dado := Color("#384d55")
	var brass := Color("#ad7b43")
	_box(Vector3(0,-0.22,-2), Vector3(24,0.44,34), "deck", floor)
	_box(Vector3(0,0.022,10), Vector3(6,0.04,15.8), "carpet", Color("#60343e"), false)
	for x in [-3.05, 3.05]:
		_box(Vector3(x,0.048,10), Vector3(0.065,0.012,15.7), "brass", brass, false)
	for x in [-12, 12]:
		_box(Vector3(x,3.95,-2), Vector3(0.47,7.9,34), "hull", hull)
		_box(Vector3(x * 0.975,0.7,-2), Vector3(0.12,1.4,33.8), "dado", dado, false)
		for z in [-15, -10, -5, 0, 5, 10, 15]:
			_box(Vector3(x * 0.965,2,z), Vector3(0.39,4,0.25), "beam", Color("#4d6266"), false)
	for z in [-19, 15]:
		_box(Vector3(0,3.95,z), Vector3(24,7.9,0.46), "hull", hull)
	# Ramp starts are at z=6 and meet the upper floor at z=-3.
	_ramp(0.0, "central", Color("#725343"))
	_ramp(8.2, "service", Color("#4a646a"))
	_heading("LOWER DECK   /   ATRIUM", Vector3(0, 3.3, 4.3), Color("#f5d9a7"))
	_heading("SERVICE RAMP  >", Vector3(6.3, 2.42, 6.65), Color("#8de1d0"), 0.007)
	for i in range(5):
		_box(Vector3(4.1+i*0.8, 0.04, 8), Vector3(0.36,0.02,0.15), "route", Color("#54a396"), false)
	_box(Vector3(-7.9,0.45,6.6),Vector3(3.8,0.9,1.0),"leather",Color("#633c3e"))
	_box(Vector3(-7.9,1.1,6.94),Vector3(3.8,0.56,0.31),"leather",Color("#633c3e"))
	for x in [-8.4, -5.5, 5.5, 10.5]:
		_box(Vector3(x,2.95,11),Vector3(0.37,5.9,0.34),"beam",Color("#4d6266"))

func _build_upper() -> void:
	var rail := Color("#61757a")
	_box(Vector3(0,UPPER-0.22,-11), Vector3(24,0.44,16), "deck", Color("#273c48"))
	_box(Vector3(0,7.8,-9), Vector3(24,0.3,20), "hull", Color("#192d39"))
	_box(Vector3(0,UPPER+0.032,-9.8), Vector3(17,0.024,1.85), "carpet", Color("#60343e"), false)
	for segment in [Vector2(-11.7,-1.95), Vector2(1.95,6.25), Vector2(10.20,11.7)]:
		_box(Vector3((segment.x+segment.y)/2.0,UPPER+0.57,-3.1),Vector3(segment.y-segment.x,1.14,0.14),"rail",rail)
	for x in [-9.3,-5,-0.6,3.8,8.1]:
		_box(Vector3(x,5.8,-18.69),Vector3(3.42,1.9,0.08),"windows",Color("#3d778b"),false)
		_box(Vector3(x,5.8,-18.58),Vector3(0.11,1.9,0.13),"rail",rail,false)
		_box(Vector3(x,5.06,-18.55),Vector3(3.58,0.11,0.19),"rail",rail,false)

	_box(MUSTER+Vector3(0,0.03,0),Vector3(5.4,0.055,3.6),"muster",Color("#427d76"),false)
	for x in [-2.65,2.65]:
		_box(MUSTER+Vector3(x,0.064,0),Vector3(0.12,0.025,3.55),"mint",Color("#68d8c5"),false)
	_heading("MUSTER POINT", MUSTER+Vector3(0,2.5,-2.1),Color("#a4f5df"),0.009)
	var boat := preload("res://art/lifeboat.glb").instantiate() as Node3D
	boat.position = MUSTER + Vector3(0,0.14,-3.05)
	boat.rotation.y = PI/2
	add_child(boat)

func _build_fittings() -> void:
	gate = Node3D.new()
	gate.position = Vector3(0,4.12,-3.25)
	add_child(gate)
	var slab := _box(Vector3(0,1.2,0),Vector3(3.8,2.4,0.42),"bulkhead",Color("#8a3e3c"),true,gate)
	slab.name = "FloodDoor"
	for x in [-1.82,1.82]:
		_box(Vector3(x,5,-3.24),Vector3(0.18,2,0.64),"rail",Color("#61757a"),false)
	_box(Vector3(0,6.65,-3.25),Vector3(4,0.30,0.66),"rail",Color("#61757a"),false)
	gate_indicator = _box(Vector3(0,6.64,-2.9),Vector3(0.74,0.10,0.08),"mint",Color("#68d8c5"),false)
	_box(PUMP+Vector3(0,0.65,0),Vector3(0.75,1.3,0.72),"machine",Color("#a45b36"))
	pump_indicator = _box(PUMP+Vector3(0,1.34,0),Vector3(0.49,0.15,0.45),"mint",Color("#68d8c5"),false)
	_heading("FLOOD PUMP", PUMP+Vector3(0,2.08,0.02),Color("#b0eadc"),0.004)
	for z in [11.3,3.4,-6.7,-14.8]:
		for x in [-6.2,6.2]:
			_box(Vector3(x,7.14,z),Vector3(1.04,0.14,0.8),"lamp",Color("#ffd39b"),false)
			_light(Vector3(x,6.91,z),Color("#ffc382"),2.0,8.5)
	for point in [Vector3(-4,2.9,7), Vector3(6.7,2.8,4.0), Vector3(-1.7,5.5,-4), Vector3(9.5,5.65,-9)]:
		emergency.append(_light(point,Color("#ff4636"),0.18,5.0))
	water = _box(Vector3(0,-0.2,-2),Vector3(23.5,0.055,33.5),"flood",Color("#197da6"),false)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.025,0.39,0.56,0.55)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.21
	wet.metallic = 0.31
	wet.cull_mode = BaseMaterial3D.CULL_DISABLED
	water.material_override = wet

func _ramp(x: float, kind: String, tint: Color) -> void:
	var slope := atan2(UPPER,9.0)
	var ramp_root := Node3D.new()
	ramp_root.position = Vector3(x,UPPER/2.0,1.5)
	ramp_root.rotation.x = slope
	add_child(ramp_root)
	_box(Vector3(0,-0.15,0),Vector3(3.65,0.3,sqrt(81.0+UPPER*UPPER)),kind,tint,true,ramp_root)
	for z in range(-4,5):
		_box(Vector3(0,0.012,z),Vector3(3.4,0.025,0.08),"brass",Color("#ad7b43"),false,ramp_root)
	for edge in [-1.86,1.86]:
		_box(Vector3(edge,0.46,0),Vector3(0.085,0.78,9.65),"rail",Color("#61757a"),true,ramp_root)

func _heading(caption: String, point: Vector3, color: Color, scale: float = 0.01) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.position = point
	sign.font_size = 45
	sign.outline_size = 9
	sign.pixel_size = scale
	sign.modulate = color
	sign.no_depth_test = false
	sign.double_sided = false
	add_child(sign)

func _light(point: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var spot := OmniLight3D.new()
	spot.position = point
	spot.light_color = color
	spot.light_energy = energy
	spot.omni_range = reach
	add_child(spot)
	return spot

func _material(key: String, color: Color, glow: float = 0.0) -> StandardMaterial3D:
	if not palette.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.78
		if glow > 0.0:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = glow
		palette[key] = mat
	return palette[key]

func _box(point: Vector3, size: Vector3, style: String, tint: Color, solid: bool = true, into: Node3D = null) -> MeshInstance3D:
	if into == null:
		into = self
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.position = point
	mesh.material_override = _material(style, tint, 0.6 if style == "lamp" else 0.0)
	into.add_child(mesh)
	if solid:
		var static_body := StaticBody3D.new()
		static_body.position = point
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		static_body.add_child(collision)
		into.add_child(static_body)
	return mesh
