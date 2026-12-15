extends Node3D
## Lo que hay afuera de la estación: Júpiter, el Sol o un agujero negro.
## El menú del inicio llama a build() con el destino elegido.

const DIR := Vector3(0.55, -0.6, -0.58)   # hacia dónde está el cuerpo gigante (abajo y a un lado)

@export_enum("jupiter", "sol", "agujero") var destino := "jupiter"

@onready var luz: DirectionalLight3D = $"../Luz"
@onready var env: WorldEnvironment = $"../WorldEnvironment"


func _ready() -> void:
	build(destino)


func build(which: String) -> void:
	destino = which
	for c in get_children():
		c.queue_free()
	var d := DIR.normalized()
	var sky_mat := env.environment.sky.sky_material as ShaderMaterial
	match which:
		"jupiter":
			_sphere(6300.0, d * 8000.0, _shader_mat("res://shaders/planeta.gdshader"), 64)
			# Una luna pequeña, para que veas lo enorme que es el planeta.
			var moon_mat := StandardMaterial3D.new()
			moon_mat.albedo_color = Color(0.75, 0.68, 0.45)
			moon_mat.roughness = 1.0
			_sphere(110.0, Vector3(-0.35, 0.25, -1.0).normalized() * 3500.0, moon_mat, 16)
			# El Sol está muy lejos: ilumina a Júpiter de lado (se ve medio planeta en sombra).
			_aim_light(d.cross(Vector3.UP).normalized() - d * 0.6, Color(1.0, 0.95, 0.88), 1.0, true)
			sky_mat.set_shader_parameter("brillo_estrellas", 0.8)
		"sol":
			var sun := _sphere(7000.0, d * 8500.0, _shader_mat("res://shaders/sol.gdshader"), 64)
			var corona := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2.ONE * (7000.0 * 2.0 / 0.76)
			corona.mesh = q
			corona.material_override = _shader_mat("res://shaders/corona.gdshader")
			corona.layers = 2
			corona.position = sun.position
			add_child(corona)
			_aim_light(-d, Color(1.0, 0.82, 0.6), 1.5, false)
			sky_mat.set_shader_parameter("brillo_estrellas", 0.5)
		"agujero":
			var rs := 1300.0
			var radius := 13.0
			var mat := _shader_mat("res://shaders/agujero_negro.gdshader")
			mat.set_shader_parameter("rs", rs)
			mat.set_shader_parameter("radio_impostor", radius)
			# Lo vemos casi de canto, un poquito desde arriba, y algo inclinado: más dramático.
			var up := (Vector3.UP - d * d.y).normalized().rotated(d, deg_to_rad(14.0))
			var n := (up * cos(deg_to_rad(9.0)) - d * sin(deg_to_rad(9.0))).normalized()
			mat.set_shader_parameter("normal_disco", n)
			_sphere(rs * radius, d * 19000.0, mat, 48)
			# La única luz es el brillo naranja del disco, muy tenue.
			_aim_light(-d, Color(1.0, 0.6, 0.3), 0.35, false)
			sky_mat.set_shader_parameter("brillo_estrellas", 1.0)


func _sphere(radius: float, pos: Vector3, mat: Material, segments: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segments
	sm.rings = segments / 2
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.layers = 2
	add_child(mi)
	return mi


func _shader_mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m


## Apunta la luz del espacio: "travel" es hacia dónde viaja la luz.
func _aim_light(travel: Vector3, color: Color, energy: float, show_in_sky: bool) -> void:
	travel = travel.normalized()
	var up := Vector3.UP if absf(travel.y) < 0.95 else Vector3.RIGHT
	luz.global_transform = Transform3D(Basis.looking_at(travel, up), Vector3.ZERO)
	luz.light_color = color
	luz.light_energy = energy
	luz.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY if show_in_sky else DirectionalLight3D.SKY_MODE_LIGHT_ONLY
