extends Node3D
## Lo que hay afuera de la estación: Júpiter, el Sol, un agujero negro o un pulsar.
## El menú del inicio llama a build() con el destino elegido.

const DIR := Vector3(0.55, -0.6, -0.58)   # hacia dónde está el cuerpo gigante (abajo y a un lado)

@export_enum("jupiter", "sol", "agujero", "pulsar") var destino := "jupiter"

# El pulsar gira y sus haces barren la estación como un faro.
const PULSAR_DIST := 6000.0
const PULSAR_OMEGA := 7.85      # radianes por segundo: 1.25 vueltas por segundo
const PULSAR_INCL := 0.26       # ángulo entre los haces y el eje de giro (unos 15 grados)
var pulsar_mat: ShaderMaterial
var eje_rot := Vector3.UP
var fase := 0.0
var destello := 0.0             # 0..1: qué tanto te está pegando el haz ahora mismo

@onready var luz: DirectionalLight3D = $"../Luz"
@onready var luz_planeta: DirectionalLight3D = $"../LuzPlaneta"   # la luz que rebota en el planeta
@onready var env: WorldEnvironment = $"../WorldEnvironment"


func _ready() -> void:
	build(destino)


func build(which: String) -> void:
	destino = which
	pulsar_mat = null
	destello = 0.0
	for c in get_children():
		c.queue_free()
	var d := DIR.normalized()
	var sky_mat := env.environment.sky.sky_material as ShaderMaterial
	match which:
		"jupiter":
			var planet := _sphere(6300.0, d * 8000.0, _shader_mat("res://shaders/planeta.gdshader"), 256)
			# El brillo del aire sobre el borde del planeta.
			# El Sol pega de lado y un poco desde atrás de la estación: debajo de ti es de día,
			# pero se ve la línea donde empieza la noche del planeta.
			var sun_travel := (d.cross(Vector3.UP).normalized() * 0.9 + d * 0.45).normalized()
			var sun_dir := -sun_travel
			var air := _shader_mat("res://shaders/atmosfera.gdshader")
			air.set_shader_parameter("radio_planeta", 6300.0)
			air.set_shader_parameter("dir_sol", sun_dir)
			planet.material_override.set_shader_parameter("dir_sol", sun_dir)
			_sphere(6300.0 * 1.06, d * 8000.0, air, 128).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Una luna pequeña, para que veas lo enorme que es el planeta: roca gris-amarilla con cráteres.
			var moon_mat := StandardMaterial3D.new()
			moon_mat.albedo_color = Color(0.8, 0.72, 0.52)
			moon_mat.albedo_texture = _noise_tex(0.02, false)
			moon_mat.normal_enabled = true
			moon_mat.normal_texture = _noise_tex(0.05, true)
			moon_mat.roughness = 1.0
			_sphere(110.0, Vector3(-0.35, 0.25, -1.0).normalized() * 3500.0, moon_mat, 64)
			# El Sol está muy lejos: ilumina a Júpiter de lado (se ve medio planeta en sombra).
			_aim_light(sun_travel, Color(1.0, 0.96, 0.9), 2.2, true)
			# El lado de día de Júpiter alumbra la estación desde abajo, con su color crema.
			_aim(luz_planeta, -d, Color(0.95, 0.8, 0.6), 0.3)
			sky_mat.set_shader_parameter("brillo_estrellas", 0.8)
		"sol":
			var sun := _sphere(7000.0, d * 8500.0, _shader_mat("res://shaders/sol.gdshader"), 64)
			# La corona va en una esfera enorme alrededor del Sol, vista por dentro.
			_sphere(40000.0, sun.position, _shader_mat("res://shaders/corona.gdshader"), 32).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_aim_light(-d, Color(1.0, 0.88, 0.72), 4.0, false)
			sky_mat.set_shader_parameter("brillo_estrellas", 0.5)
		"agujero":
			var rs := 1700.0
			var radius := 12.0
			var mat := _shader_mat("res://shaders/agujero_negro.gdshader")
			mat.set_shader_parameter("rs", rs)
			mat.set_shader_parameter("radio_impostor", radius)
			# Lo vemos casi de canto, un poquito desde arriba, y algo inclinado: más dramático.
			var up := (Vector3.UP - d * d.y).normalized().rotated(d, deg_to_rad(14.0))
			var n := (up * cos(deg_to_rad(9.0)) - d * sin(deg_to_rad(9.0))).normalized()
			mat.set_shader_parameter("normal_disco", n)
			_sphere(rs * radius, d * 21500.0, mat, 48)
			# La única luz es el brillo naranja del disco, muy tenue.
			_aim_light(-d, Color(1.0, 0.6, 0.3), 0.6, false)
			sky_mat.set_shader_parameter("brillo_estrellas", 1.0)
		"pulsar":
			# El eje de giro va hacia arriba (como lo ves desde la estación), un poquito
			# inclinado hacia ti para que el anillo de la nube se vea como un óvalo.
			# Los haces salen uno hacia arriba y otro hacia abajo, dando vueltas alrededor del eje.
			var up := (Vector3.UP - d * d.dot(Vector3.UP)).normalized()
			eje_rot = up.rotated(up.cross(d).normalized(), deg_to_rad(-20.0)).normalized()
			pulsar_mat = _shader_mat("res://shaders/pulsar.gdshader")
			pulsar_mat.set_shader_parameter("eje_rot", eje_rot)
			pulsar_mat.set_shader_parameter("omega", PULSAR_OMEGA)
			pulsar_mat.set_shader_parameter("inclinacion", PULSAR_INCL)
			var halo := _sphere(PULSAR_DIST * 1.25, d * PULSAR_DIST, pulsar_mat, 32)
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			halo.extra_cull_margin = 16384.0
			fase = 0.3
			# Luz fría y débil... hasta que el haz te pega.
			_aim_light(-d, Color(0.7, 0.8, 1.0), 0.4, false)
			sky_mat.set_shader_parameter("brillo_estrellas", 1.0)


## El pulsar gira: mueve los haces, y cada vez que el de arriba se voltea hacia la estación
## hay un destello y un pulso.
func _process(delta: float) -> void:
	if pulsar_mat == null:
		return
	var before := fase
	fase += PULSAR_OMEGA * delta
	var s := -DIR.normalized()
	var hacia := (s - eje_rot * s.dot(eje_rot)).normalized()  # hacia la estación, de lado
	var lado := (eje_rot * cos(PULSAR_INCL) + hacia * sin(PULSAR_INCL)).normalized()
	var beam := lado.rotated(eje_rot, fase)  # en fase 0 (y cada vuelta) el haz se inclina hacia ti
	pulsar_mat.set_shader_parameter("eje_haz", beam)
	var cerca := wrapf(fase, -PI, PI)
	destello = maxf(destello - delta * 3.5, exp(-pow(cerca / 0.35, 2.0)))
	luz.light_energy = 0.4 + destello * 5.0
	if floori(before / TAU) != floori(fase / TAU):
		Sonido.play("pulso", -2.0, true)  # retumba la estación (y la radio del traje)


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
	mi.layers = 4  # capa de los cuerpos gigantes (la luz que rebota en el planeta no los ilumina)
	add_child(mi)
	return mi


func _noise_tex(freq: float, normal: bool) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 6
	var t := NoiseTexture2D.new()
	t.width = 1024
	t.height = 512
	t.seamless = true
	t.noise = n
	t.as_normal_map = normal
	t.bump_strength = 6.0
	return t


func _shader_mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m


## Apunta la luz del espacio: "travel" es hacia dónde viaja la luz.
func _aim_light(travel: Vector3, color: Color, energy: float, show_in_sky: bool) -> void:
	_aim(luz, travel, color, energy)
	luz_planeta.visible = false  # solo Júpiter la prende (después de esto)
	luz.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY if show_in_sky else DirectionalLight3D.SKY_MODE_LIGHT_ONLY


func _aim(l: DirectionalLight3D, travel: Vector3, color: Color, energy: float) -> void:
	travel = travel.normalized()
	var up := Vector3.UP if absf(travel.y) < 0.95 else Vector3.RIGHT
	l.global_transform = Transform3D(Basis.looking_at(travel, up), Vector3.ZERO)
	l.light_color = color
	l.light_energy = energy
	l.visible = true


## F6: calidad alta / ligera, por si en tu compu se siente lento.
## Ligera apaga la luz que rebota (SDFGI y SSIL), los rayos de luz en el aire y los reflejos.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6:
		var e := env.environment
		var on := not e.sdfgi_enabled
		e.sdfgi_enabled = on
		e.ssil_enabled = on
		e.ssr_enabled = on
		e.volumetric_fog_enabled = on
