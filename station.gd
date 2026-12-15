@tool
extends Node3D
## Construye la estación espacial con código: módulos redondos, ventanas, paneles,
## barandales, luces y cables. Es @tool para que también la veas en el editor.
##
## Para cambiar la forma de la estación, mira la función _build_station() de abajo:
## cada línea module(...) es un módulo. Los números son metros.

const R_OUT := 1.9   # radio exterior de los módulos (casco)
const R_IN := 1.6    # radio interior (la pared)
const RACK := 1.2    # distancia del centro a la cara de los paneles: el pasillo mide 2.4 m

var rng := RandomNumberGenerator.new()
var hull: CSGCombiner3D      # todo lo sólido del casco
var interior: CSGCombiner3D  # el hueco por dentro (se resta del casco)
var holes: CSGCombiner3D     # los huecos de las ventanas (también se restan)
var details: Node3D          # paneles, luces y demás cosas de adentro
var lights: Array[OmniLight3D] = []

# Materiales
var m_white := _mat(Color(0.9, 0.9, 0.91), 0.5)
var m_cream := _mat(Color(0.84, 0.82, 0.77), 0.7)
var m_grey := _mat(Color(0.55, 0.57, 0.6), 0.4, 0.5)
var m_dark := _mat(Color(0.1, 0.11, 0.13), 0.6)
var m_rail := _mat(Color(1.0, 0.75, 0.12), 0.35, 0.3)
var m_blue := _mat(Color(0.25, 0.33, 0.5), 0.8)
var m_red := _mat(Color(0.75, 0.12, 0.1), 0.5)
var m_bag := _mat(Color(0.78, 0.72, 0.6), 0.95)
var m_hull := _mat(Color(0.85, 0.85, 0.86), 0.45, 0.2)
var m_screen := _glow(Color(0.25, 0.7, 1.0), 1.2)
var m_screen_green := _glow(Color(0.3, 1.0, 0.5), 1.0)
var m_strip := _glow(Color(1.0, 0.95, 0.85), 0.7)
var m_red_light := _glow(Color(1.0, 0.1, 0.05), 3.0)
var m_glass := _glass()


func _ready() -> void:
	for c in get_children():
		c.free()
	lights.clear()
	rng.seed = 7  # misma "suerte" siempre: la estación sale igual cada vez
	_build_station()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	# La luz roja de la esclusa parpadea despacio.
	var t := Time.get_ticks_msec() / 1000.0
	for l in lights:
		if l.has_meta("pulse"):
			l.light_energy = 0.3 + 0.25 * sin(t * 2.5)


func _build_station() -> void:
	hull = CSGCombiner3D.new()
	hull.name = "Casco"
	hull.use_collision = true
	add_child(hull)
	var shells := CSGCombiner3D.new()
	interior = CSGCombiner3D.new()
	interior.operation = CSGShape3D.OPERATION_SUBTRACTION
	holes = CSGCombiner3D.new()
	holes.operation = CSGShape3D.OPERATION_SUBTRACTION
	hull.add_child(shells)
	hull.add_child(interior)
	hull.add_child(holes)
	hull.material_override = m_hull
	details = Node3D.new()
	details.name = "Detalles"
	add_child(details)

	# Nodo central: una esfera de la que salen los módulos.
	_csg_sphere(shells, 2.4, Vector3.ZERO)
	_csg_sphere(interior, 2.0, Vector3.ZERO)
	_hub_details()

	# module(nombre, dirección, largo, ventanas (metros desde el inicio), tipo)
	_module("Laboratorio", Vector3.BACK, 9.0, [1.5, 4.0, 6.5], "lab")
	_module("Habitacion", Vector3.FORWARD, 6.0, [2.0, 4.5], "casa")
	_module("Cupula", Vector3.RIGHT, 1.6, [], "cupula")
	_module("Esclusa", Vector3.LEFT, 3.0, [], "esclusa")


## Un módulo es un tubo que sale del nodo central hacia "dir".
func _module(mod_name: String, dir: Vector3, length: float, windows: Array, kind: String) -> void:
	var root := Node3D.new()
	root.name = mod_name
	details.add_child(root)
	# El módulo se construye a lo largo de +Z y luego se gira hacia "dir".
	var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	var b := Basis.looking_at(-dir, up)
	root.transform = Transform3D(b, dir * 1.8)
	var xf := root.transform

	var capped := kind != "cupula"
	# Casco por fuera (con tapa al final) y hueco por dentro.
	_csg_tube(hull.get_child(0), R_OUT, 0.0, length + (0.3 if capped else 0.0), xf)
	_csg_tube(interior, R_IN, -1.0, length, xf)

	# Marco grueso donde el módulo se une con el nodo central (como una escotilla abierta).
	_ring(root, Vector3(0, 0, 0.35), 1.42, 1.6, m_grey)
	if capped:
		_ring(root, Vector3(0, 0, length - 0.1), 1.42, 1.6, m_grey)

	# Ventanas redondas a los lados.
	var window_z: Array[float] = []
	for w in windows:
		var wz := 1.075 + roundf(w - 1.075)  # centramos la ventana en uno de los paneles
		window_z.append(wz)
		for side in [-1.0, 1.0]:
			_porthole(root, xf, Vector3(side, 0, 0), wz, 0.33)

	# Paneles por dentro: arriba, abajo y a los lados (menos donde hay ventana).
	var z := 0.6
	var end_z := length - (0.4 if capped else -0.2)
	if kind == "cupula":
		end_z = length - 0.1
	while z + 0.95 <= end_z:
		var center := z + 0.475
		var near_window := false
		for wz in window_z:
			if absf(wz - center) < 0.3:
				near_window = true
		_rack(root, Vector3.UP, center, kind)
		_rack(root, Vector3.DOWN, center, kind)
		if not near_window:
			_rack(root, Vector3.LEFT, center, kind)
			_rack(root, Vector3.RIGHT, center, kind)
		else:
			_window_frame_panels(root, center)
		z += 1.0
	var run_end := z - 0.05
	if run_end > 1.5:
		_corners(root, 0.6, run_end)
		_rails(root, 0.6, run_end)

	# Luces del techo cada 2.5 m.
	var lz := 1.2
	while lz < length - 0.3:
		_light(root, Vector3(0, 0.9, lz), Color(1.0, 0.95, 0.88), 0.45, 3.5)
		lz += 2.5

	match kind:
		"lab":
			_end_window(root, xf, length, 0.55)
			_lab_extras(root, length)
		"casa":
			_house_extras(root, length)
		"cupula":
			_cupola(root, xf, length)
		"esclusa":
			_airlock(root, length)


# ---------------------------------------------------------------- piezas grandes

func _hub_details() -> void:
	var hub := Node3D.new()
	hub.name = "NodoCentral"
	details.add_child(hub)
	# Aros de metal arriba y abajo (donde no hay módulos), para que la esfera no se vea lisa.
	for y in [-1.7, -1.85, 1.7, 1.85]:
		var rr := sqrt(4.0 - y * y)
		var ring := _ring(hub, Vector3(0, y, 0), rr - 0.08, rr + 0.02, m_grey)
		ring.rotation = Vector3.ZERO
	for y in [-1.95, 1.95]:
		_cyl(hub, 0.3, 0.04, Vector3(0, y, 0), Vector3.ZERO, m_strip)
	_light(hub, Vector3(0, 1.2, 0), Color(1.0, 0.95, 0.88), 1.0, 5.0)
	var label := Label3D.new()
	label.text = "NODO 1"
	label.font_size = 64
	label.pixel_size = 0.004
	label.modulate = Color(0.15, 0.2, 0.3)
	label.position = Vector3(0, -1.6, 0)
	label.rotation = Vector3(-PI / 2, 0, 0)
	hub.add_child(label)
	# Unas cosas flotando sueltas (si chocas con ellas, se mueven).
	_floating_bag(Vector3(0.6, 0.5, 0.3), Vector3(0.2, 0.4, 0.1))
	_floating_bag(Vector3(-0.7, -0.6, -0.4), Vector3(-0.1, 0.2, 0.3))
	_floating_tablet(Vector3(0.3, -0.4, -0.9))


func _cupola(root: Node3D, xf: Transform3D, length: float) -> void:
	# Domo de vidrio con ventanas grandes, al final del módulo, mirando al planeta.
	var c := xf * Vector3(0, 0, length)
	_csg_sphere(hull.get_child(0), R_OUT, c)
	_csg_sphere(interior, R_IN, c)
	# Ventana central grande y seis alrededor.
	var dirs: Array[Vector3] = [Vector3(0, 0, 1)]
	for i in 6:
		var a := TAU * i / 6.0
		dirs.append(Vector3(cos(a) * 0.82, sin(a) * 0.82, 0.57).normalized())
	for i in dirs.size():
		var d: Vector3 = dirs[i]
		var hole := CSGCylinder3D.new()
		hole.radius = 0.62 if i == 0 else 0.48
		hole.height = 1.2
		hole.sides = 32
		hole.transform = xf * Transform3D(_basis_y_to(d), Vector3(0, 0, length) + d * 1.75)
		holes.add_child(hole)
		var frame := _ring(root, Vector3(0, 0, length) + d * 1.6, hole.radius, hole.radius + 0.1, m_grey)
		frame.basis = _basis_y_to(d)
	# Vidrio: media esfera transparente (con colisión para que no te salgas).
	# Quitamos la "tapa" plana de la media esfera para que puedas entrar al domo.
	var sm := SphereMesh.new()
	sm.radius = 1.75
	sm.height = 1.75
	sm.is_hemisphere = true
	sm.radial_segments = 48
	sm.rings = 12
	var all_faces := sm.get_faces()
	var dome_faces := PackedVector3Array()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, all_faces.size(), 3):
		if absf(all_faces[i].y) + absf(all_faces[i + 1].y) + absf(all_faces[i + 2].y) < 0.01:
			continue  # es parte de la tapa
		for k in 3:
			dome_faces.append(all_faces[i + k])
			st.add_vertex(all_faces[i + k])
	st.generate_normals()
	var glass := MeshInstance3D.new()
	glass.mesh = st.commit()
	glass.material_override = m_glass
	glass.position = Vector3(0, 0, length)
	glass.rotation = Vector3(PI / 2, 0, 0)  # la media esfera apunta hacia afuera del módulo
	root.add_child(glass)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var dome_shape := ConcavePolygonShape3D.new()
	dome_shape.set_faces(dome_faces)
	dome_shape.backface_collision = true
	shape.shape = dome_shape
	body.add_child(shape)
	glass.add_child(body)
	# Consola de control abajo, para mirar el planeta.
	_box(root, Vector3(1.4, 0.35, 0.5), Vector3(0, -1.15, length - 0.3), Vector3(-0.4, 0, 0), m_white, true)
	for i in 3:
		_box(root, Vector3(0.36, 0.22, 0.02), Vector3(-0.45 + i * 0.45, -0.98, length - 0.18), Vector3(-0.4, 0, 0), m_screen if i != 1 else m_screen_green)
	_light(root, Vector3(0, -0.8, length - 0.4), Color(0.5, 0.7, 1.0), 0.3, 2.5)


func _airlock(root: Node3D, length: float) -> void:
	# Compuerta redonda con volante y franjas de advertencia. Por ahora está cerrada.
	var door := Node3D.new()
	door.name = "Compuerta"
	door.position = Vector3(0, 0, length - 0.05)
	root.add_child(door)
	_cyl(door, 1.05, 0.12, Vector3.ZERO, Vector3(PI / 2, 0, 0), m_grey)
	_cyl(door, 0.85, 0.14, Vector3(0, 0, -0.02), Vector3(PI / 2, 0, 0), m_white)
	var wheel := _ring(door, Vector3(0, 0, -0.18), 0.28, 0.34, m_dark)
	wheel.rotation = Vector3(PI / 2, 0, 0)
	for a in [0.0, PI / 3, 2 * PI / 3]:
		_box(door, Vector3(0.6, 0.04, 0.04), Vector3(0, 0, -0.18), Vector3(0, 0, a), m_dark)
	_cyl(door, 0.08, 0.2, Vector3(0, 0, -0.12), Vector3(PI / 2, 0, 0), m_dark)
	for i in 10:
		var a := TAU * i / 10.0
		_box(door, Vector3(0.18, 0.08, 0.02), Vector3(cos(a), sin(a), -0.08) * Vector3(0.95, 0.95, 1), Vector3(0, 0, a + PI / 2), m_rail if i % 2 == 0 else m_dark)
	var label := Label3D.new()
	label.text = "ESCLUSA"
	label.font_size = 48
	label.pixel_size = 0.004
	label.modulate = Color(0.85, 0.1, 0.05)
	label.position = Vector3(0, 0.62, -0.1)
	label.rotation = Vector3(0, PI, 0)
	door.add_child(label)
	_box(root, Vector3(0.25, 0.08, 0.08), Vector3(0, 1.15, length - 0.5), Vector3.ZERO, m_red_light)
	var red := _light(root, Vector3(0, 0.95, length - 0.6), Color(1, 0.1, 0.05), 0.4, 2.5)
	red.set_meta("pulse", true)
	# Trajes espaciales colgados a los lados.
	for side in [-1.0, 1.0]:
		var suit := Node3D.new()
		suit.position = Vector3(side * 0.9, 0, 0.9)
		suit.scale = Vector3.ONE * 0.8
		suit.rotation = Vector3(0, -side * PI / 2, 0)
		root.add_child(suit)
		_capsule(suit, 0.24, 0.9, Vector3(0, -0.05, 0), Vector3.ZERO, m_white)
		_sphere(suit, 0.17, Vector3(0, 0.55, 0), m_white)
		_sphere(suit, 0.12, Vector3(0, 0.55, 0.08), _glow(Color(0.9, 0.6, 0.2), 0.3))
		_capsule(suit, 0.07, 0.6, Vector3(0.3, 0.05, 0), Vector3(0, 0, 0.2), m_white)
		_capsule(suit, 0.07, 0.6, Vector3(-0.3, 0.05, 0), Vector3(0, 0, -0.2), m_white)
		_box(suit, Vector3(0.36, 0.45, 0.16), Vector3(0, 0.05, -0.22), Vector3.ZERO, m_grey)


func _lab_extras(root: Node3D, length: float) -> void:
	# Cables que corren por una esquina.
	for i in 3:
		_cyl(root, 0.025, length - 1.0, Vector3(0.95 + i * 0.05, 0.95 - i * 0.05, length / 2.0), Vector3(PI / 2, 0, 0), [m_dark, m_red, m_blue][i])
	_floating_tablet(root.transform * Vector3(0.2, 0.3, 3.0))
	_floating_bag(root.transform * Vector3(-0.3, -0.5, 5.5), Vector3(0.1, -0.3, 0.2))


func _house_extras(root: Node3D, length: float) -> void:
	# Sacos de dormir amarrados a la pared y una foto.
	for z in [1.0, 3.3]:
		var bag := _capsule(root, 0.3, 1.7, Vector3(-1.0, 0, z + 0.5), Vector3.ZERO, m_blue)
		bag.scale = Vector3(1, 1, 0.5)
		bag.rotation = Vector3(0, PI / 2, 0)
		_box(root, Vector3(0.04, 1.2, 0.04), Vector3(-1.05, 0, z + 0.5), Vector3.ZERO, m_dark)
	_box(root, Vector3(0.02, 0.2, 0.28), Vector3(1.18, 0.2, 2.7), Vector3.ZERO, _glow(Color(0.4, 0.6, 0.9), 0.4))
	_floating_bag(root.transform * Vector3(0.2, 0.4, 3.5), Vector3(0.3, 0.1, -0.2))


# ---------------------------------------------------------------- piezas del interior

## Un panel (como los "racks" de la estación real) en una de las cuatro paredes.
func _rack(root: Node3D, side: Vector3, z: float, kind: String) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(0, 0, z)
	holder.basis = Basis(Vector3.BACK, Vector3.UP.signed_angle_to(side, Vector3.BACK))  # gira el panel hacia su pared
	root.add_child(holder)
	var depth := 0.3
	var face := RACK
	# El panel base (con colisión).
	var base_mat: StandardMaterial3D = m_white if rng.randf() < 0.7 else m_cream
	_box(holder, Vector3(1.0, depth, 0.95), Vector3(0, face + depth / 2.0, 0), Vector3.ZERO, base_mat, true)
	# Detalles en la cara del panel, al azar.
	var roll := rng.randf()
	var y := face - 0.01
	if kind == "esclusa":
		roll = 0.95
	if roll < 0.25:  # pantalla
		_box(holder, Vector3(0.45, 0.02, 0.3), Vector3(rng.randf_range(-0.15, 0.15), y, 0), Vector3.ZERO, m_dark)
		_box(holder, Vector3(0.4, 0.02, 0.25), Vector3(0, y - 0.005, 0), Vector3.ZERO, m_screen if rng.randf() < 0.6 else m_screen_green)
	elif roll < 0.5:  # casillero con manija
		_box(holder, Vector3(0.85, 0.01, 0.01), Vector3(0, y, -0.2), Vector3.ZERO, m_dark)
		_box(holder, Vector3(0.85, 0.01, 0.01), Vector3(0, y, 0.2), Vector3.ZERO, m_dark)
		_box(holder, Vector3(0.25, 0.04, 0.04), Vector3(0, y - 0.02, 0), Vector3.ZERO, m_rail if rng.randf() < 0.5 else m_blue)
	elif roll < 0.7:  # rejilla de ventilación
		for i in 6:
			_box(holder, Vector3(0.6, 0.015, 0.025), Vector3(0, y, -0.2 + i * 0.08), Vector3.ZERO, m_dark)
	elif roll < 0.88:  # bolsas de carga amarradas
		for i in rng.randi_range(1, 3):
			_box(holder, Vector3(rng.randf_range(0.25, 0.45), rng.randf_range(0.15, 0.25), rng.randf_range(0.25, 0.4)), Vector3(-0.3 + i * 0.3, y - 0.1, rng.randf_range(-0.2, 0.2)), Vector3(0, rng.randf_range(-0.2, 0.2), 0), m_bag, true)
		_box(holder, Vector3(0.9, 0.01, 0.03), Vector3(0, y - 0.21, 0), Vector3.ZERO, m_dark)
	else:  # tablero de botones
		for i in 4:
			for j in 2:
				var mat: StandardMaterial3D = [m_red, m_rail, m_blue, m_grey][rng.randi() % 4]
				_box(holder, Vector3(0.06, 0.03, 0.06), Vector3(-0.27 + i * 0.18, y - 0.01, -0.1 + j * 0.2), Vector3.ZERO, mat)
	# Tornillos en las esquinas.
	for cx in [-0.45, 0.45]:
		for cz in [-0.42, 0.42]:
			_box(holder, Vector3(0.03, 0.01, 0.03), Vector3(cx, y, cz), Vector3.ZERO, m_grey)


## Donde hay ventana, en vez de panel ponemos un marco que deja ver hacia afuera.
func _window_frame_panels(root: Node3D, z: float) -> void:
	for side in [-1.0, 1.0]:
		for dz in [-0.41, 0.41]:
			_box(root, Vector3(0.3, 1.0, 0.16), Vector3(side * (RACK + 0.15), 0, z + dz), Vector3.ZERO, m_white, true)
		for dy in [-0.42, 0.42]:
			_box(root, Vector3(0.3, 0.16, 0.56), Vector3(side * (RACK + 0.15), dy, z), Vector3.ZERO, m_white, true)


## Esquinas en diagonal: hacen que el pasillo sea octagonal. Algunas llevan tira de luz.
func _corners(root: Node3D, z0: float, z1: float) -> void:
	var length := z1 - z0
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var p := Vector3(cos(a), sin(a), 0) * 1.32
		_box(root, Vector3(0.95, 0.05, length), Vector3(p.x, p.y, (z0 + z1) / 2.0), Vector3(0, 0, a - PI / 2), m_white, true)
		if i % 2 == 0:
			var lp := Vector3(cos(a), sin(a), 0) * 1.29
			_box(root, Vector3(0.12, 0.02, length - 0.4), Vector3(lp.x, lp.y, (z0 + z1) / 2.0), Vector3(0, 0, a - PI / 2), m_strip)


## Barandales amarillos a lo largo del módulo, en los paneles de arriba y abajo.
func _rails(root: Node3D, z0: float, z1: float) -> void:
	for y in [RACK - 0.08, -(RACK - 0.08)]:
		for x in [-0.35, 0.35]:
			_cyl(root, 0.022, z1 - z0 - 0.3, Vector3(x, y, (z0 + z1) / 2.0), Vector3(PI / 2, 0, 0), m_rail)
			var z := z0 + 0.3
			while z < z1 - 0.2:
				_cyl(root, 0.015, 0.08, Vector3(x, y + signf(y) * 0.04, z), Vector3.ZERO, m_grey)
				z += 1.2


func _porthole(root: Node3D, xf: Transform3D, side: Vector3, z: float, r: float) -> void:
	var hole := CSGCylinder3D.new()
	hole.radius = r
	hole.height = 1.0
	hole.sides = 32
	hole.transform = xf * Transform3D(Basis(Vector3.BACK, PI / 2), side * 1.75 + Vector3(0, 0, z))
	holes.add_child(hole)
	var glass := _cyl(root, r + 0.02, 0.02, side * 1.7 + Vector3(0, 0, z), Vector3(0, 0, PI / 2), m_glass)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = r + 0.02
	cs.height = 0.05
	shape.shape = cs
	body.add_child(shape)
	glass.add_child(body)
	var frame := _ring(root, side * 1.6 + Vector3(0, 0, z), r, r + 0.08, m_grey)
	frame.rotation = Vector3(0, 0, PI / 2)


func _end_window(root: Node3D, xf: Transform3D, length: float, r: float) -> void:
	var hole := CSGCylinder3D.new()
	hole.radius = r
	hole.height = 1.0
	hole.sides = 32
	hole.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, length + 0.15))
	holes.add_child(hole)
	var glass := _cyl(root, r + 0.02, 0.02, Vector3(0, 0, length + 0.15), Vector3(PI / 2, 0, 0), m_glass)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = r + 0.02
	cs.height = 0.05
	shape.shape = cs
	body.add_child(shape)
	glass.add_child(body)
	_ring(root, Vector3(0, 0, length - 0.02), r, r + 0.1, m_grey).rotation = Vector3(PI / 2, 0, 0)


func _floating_bag(pos: Vector3, spin: Vector3) -> void:
	var b := RigidBody3D.new()
	b.gravity_scale = 0.0
	b.position = pos
	b.angular_velocity = spin
	b.mass = 2.0
	_box(b, Vector3(0.5, 0.32, 0.35), Vector3.ZERO, Vector3.ZERO, m_bag)
	_box(b, Vector3(0.52, 0.04, 0.05), Vector3(0, 0.1, 0), Vector3.ZERO, m_dark)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 0.32, 0.35)
	shape.shape = bs
	b.add_child(shape)
	_place_dynamic(b)


func _floating_tablet(pos: Vector3) -> void:
	var b := RigidBody3D.new()
	b.gravity_scale = 0.0
	b.position = pos
	b.angular_velocity = Vector3(0.15, 0.3, 0.05)
	b.mass = 0.5
	_box(b, Vector3(0.3, 0.02, 0.2), Vector3.ZERO, Vector3.ZERO, m_dark)
	_box(b, Vector3(0.26, 0.005, 0.16), Vector3(0, 0.012, 0), Vector3.ZERO, m_screen)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.3, 0.03, 0.2)
	shape.shape = bs
	b.add_child(shape)
	_place_dynamic(b)


func _place_dynamic(b: RigidBody3D) -> void:
	# Las cosas sueltas se quedan quietas en el editor y flotan al jugar.
	b.freeze = Engine.is_editor_hint()
	add_child(b)


# ---------------------------------------------------------------- ayudantes

func _csg_tube(parent: Node, r: float, z0: float, z1: float, xf: Transform3D) -> void:
	var c := CSGCylinder3D.new()
	c.radius = r
	c.height = z1 - z0
	c.sides = 32
	c.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, (z0 + z1) / 2.0))
	parent.add_child(c)


func _csg_sphere(parent: Node, r: float, pos: Vector3) -> void:
	var s := CSGSphere3D.new()
	s.radius = r
	s.radial_segments = 48
	s.rings = 24
	s.smooth_faces = false
	s.position = pos
	parent.add_child(s)


func _box(parent: Node, size: Vector3, pos: Vector3, rot: Vector3, mat: Material, collide := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.position = pos
	m.rotation = rot
	m.material_override = mat
	parent.add_child(m)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		m.add_child(body)
	return m


func _cyl(parent: Node, r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 24
	m.mesh = cm
	m.position = pos
	m.rotation = rot
	m.material_override = mat
	parent.add_child(m)
	return m


func _sphere(parent: Node, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	m.mesh = sm
	m.position = pos
	m.material_override = mat
	parent.add_child(m)
	return m


func _capsule(parent: Node, r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	m.mesh = cm
	m.position = pos
	m.rotation = rot
	m.material_override = mat
	parent.add_child(m)
	return m


## Un aro (de frente apunta hacia Z del módulo).
func _ring(parent: Node, pos: Vector3, r_in: float, r_out: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r_in
	tm.outer_radius = r_out
	tm.rings = 48
	m.mesh = tm
	m.position = pos
	m.rotation = Vector3(PI / 2, 0, 0)
	m.material_override = mat
	parent.add_child(m)
	return m


func _light(parent: Node, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.5
	parent.add_child(l)
	lights.append(l)
	return l


func _basis_y_to(d: Vector3) -> Basis:
	# Un giro que apunta el eje Y hacia "d" (los cilindros de Godot van a lo largo de Y).
	var axis := Vector3.UP.cross(d)
	if axis.length() < 0.001:
		return Basis() if d.y > 0 else Basis(Vector3.RIGHT, PI)
	return Basis(axis.normalized(), Vector3.UP.angle_to(d))


func _mat(color: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color * 0.3
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.6, 0.75, 0.9, 0.06)
	m.roughness = 0.1
	m.metallic_specular = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
