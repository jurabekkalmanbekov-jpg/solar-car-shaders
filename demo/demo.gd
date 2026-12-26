extends Node3D

const MATERIALS := "res://addons/solar_car_shaders/materials/"
const PAINTS := ["paint_red", "paint_blue_metallic", "paint_color_shift", "paint_white_stripes", "paint_satin_black"]
const SAMPLES := ["leather", "leather_perforated", "fabric", "carbon_fiber", "brushed_metal", "walnut"]
const LAMPS := ["headlamp_projector", "headlamp_halogen", "tail_lamp"]
# Focus point, distance, yaw and pitch.
const VIEWS := [
	[Vector3(0, 0.55, 0), 6.2, -0.62, 0.17],
	[Vector3(0.62, 0.46, -2.35), 1.3, -0.35, 0.08],
	[Vector3(5.0, 0.44, 0), 2.35, 0.0, 0.12],
]

@onready var car: Node3D = $Car
@onready var camera: Camera3D = $Camera
@onready var sun: DirectionalLight3D = $Sun
@onready var label: Label = $UI/Label

var asphalt: ShaderMaterial
var glass: ShaderMaterial
var headlamp: ShaderMaterial
var paint: ShaderMaterial
var flares: Array[MeshInstance3D] = []
var paint_index := 0
var view_index := 0
var raining := false
var lights_on := true
var yaw := 0.0
var pitch := 0.0
var distance := 6.0


func _ready() -> void:
	# Duplicates keep changes made here out of the shared material files.
	asphalt = load(MATERIALS + "asphalt.tres").duplicate()
	glass = load(MATERIALS + "glass_tinted.tres").duplicate()
	$Ground.material_override = asphalt
	dress_car()
	add_samples()
	set_paint(0)
	set_view(0)
	set_rain(false)


func dress_car() -> void:
	headlamp = load(MATERIALS + "headlamp_projector.tres").duplicate()
	for part: MeshInstance3D in car.get_children():
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i)
			match source.resource_name:
				"Canopy":
					part.set_surface_override_material(i, glass)
				"Grille":
					part.set_surface_override_material(i, load(MATERIALS + "hex_grille.tres"))
				"LampUnit":
					# The car stores its lamp positions: xyz is the center, w the radius.
					var units: Array = source.get_meta("units")
					var lamps := PackedVector4Array(units)
					lamps.resize(4)
					headlamp.set_shader_parameter("lamps", lamps)
					headlamp.set_shader_parameter("lamp_count", units.size())
					headlamp.set_shader_parameter("faces_negative_z", true)
					headlamp.set_shader_parameter("mirror_x", true)
					part.set_surface_override_material(i, headlamp)
					for side: float in [-1.0, 1.0]:
						add_flare(Vector3(units[1].x * side, units[1].y, units[1].z))
				"Headlight", "Brakelight":
					var glow := StandardMaterial3D.new()
					var tail: bool = source.resource_name == "Brakelight"
					glow.albedo_color = Color(0.5, 0.02, 0.01) if tail else Color(0.8, 0.85, 0.9)
					glow.emission_enabled = true
					glow.emission = Color(1.0, 0.04, 0.01) if tail else Color(0.9, 0.95, 1.0)
					glow.emission_energy_multiplier = 2.5
					part.set_surface_override_material(i, glow)


func add_flare(at: Vector3) -> void:
	var flare := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	flare.mesh = quad
	flare.material_override = load(MATERIALS + "lamp_flare.tres")
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.extra_cull_margin = 4.0
	flare.position = at
	car.add_child(flare)
	flares.append(flare)


func add_samples() -> void:
	for i in SAMPLES.size():
		var ball := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.17
		sphere.height = 0.34
		ball.mesh = sphere
		ball.material_override = load(MATERIALS + SAMPLES[i] + ".tres")
		ball.position = Vector3(4.0 + i * 0.4, 0.17, 0.3)
		add_child(ball)
	for i in LAMPS.size():
		var lamp := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.4, 0.4)
		lamp.mesh = quad
		lamp.material_override = load(MATERIALS + LAMPS[i] + ".tres")
		lamp.position = Vector3(4.5 + i * 0.5, 0.68, 0.0)
		add_child(lamp)


func set_paint(index: int) -> void:
	paint_index = index
	paint = load(MATERIALS + PAINTS[index] + ".tres").duplicate()
	paint.set_shader_parameter("rain_beads", float(raining))
	for part: MeshInstance3D in car.get_children():
		if part in flares:
			continue
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name == "Coach":
				part.set_surface_override_material(i, paint)
	update_label()


func set_rain(on: bool) -> void:
	raining = on
	# Screen-space reflections show the car in the puddles.
	$Environment.environment.ssr_enabled = on
	asphalt.set_shader_parameter("wetness", 1.0 if on else 0.0)
	asphalt.set_shader_parameter("rain_ripples", float(on))
	glass.set_shader_parameter("rain_beads", float(on))
	paint.set_shader_parameter("rain_beads", float(on))
	update_label()


func set_lights(on: bool) -> void:
	lights_on = on
	headlamp.set_shader_parameter("power", 5.0 if on else 0.0)
	headlamp.set_shader_parameter("running_power", 1.5 if on else 0.0)
	for flare in flares:
		flare.visible = on
	update_label()


func set_view(index: int) -> void:
	view_index = index
	distance = VIEWS[index][1]
	yaw = VIEWS[index][2]
	pitch = VIEWS[index][3]
	# The car's nose points to -Z, the samples face +Z.
	if index < 2:
		yaw += PI
	move_camera()
	update_label()


func move_camera() -> void:
	var target: Vector3 = VIEWS[view_index][0]
	var direction := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.position = target + direction * distance
	camera.position.y = maxf(camera.position.y, 0.08)
	camera.look_at(target)


func update_label() -> void:
	label.text = "%s\n1-5 paint   R rain: %s   L lights: %s   Tab view   drag to orbit   wheel to zoom" % [
		PAINTS[paint_index], "on" if raining else "off", "on" if lights_on else "off"]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.006, 0.0, 1.4)
		move_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance * 0.92, 0.5)
			move_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance * 1.08, 14.0)
			move_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				set_paint(event.keycode - KEY_1)
			KEY_R:
				set_rain(not raining)
			KEY_L:
				set_lights(not lights_on)
			KEY_TAB:
				set_view((view_index + 1) % VIEWS.size())
