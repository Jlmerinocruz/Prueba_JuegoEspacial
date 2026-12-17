@tool
extends Node3D
## Construye la estación espacial con código: nodos redondos, módulos con ventanas,
## paneles, barandales, luces y cosas de la tripulación. Es @tool para que también
## la veas en el editor.
##
## Para cambiar la forma de la estación, mira _build_station(): cada línea
## _module(...) es un módulo. Los números son metros.

const R_OUT := 1.9   # radio exterior de los módulos (casco)
const R_IN := 1.6    # radio interior (la pared)
const RACK := 1.2    # distancia del centro a la cara de los paneles: el pasillo mide 2.4 m
const NODE_R := 2.0  # radio interior de los nodos (esferas)

var rng := RandomNumberGenerator.new()
var shells: CSGCombiner3D    # todo lo sólido del casco
var interior: CSGCombiner3D  # el hueco por dentro (se resta del casco)
var holes: CSGCombiner3D     # los huecos de las ventanas (también se restan)
var walls: CSGCombiner3D     # paredes que van por dentro de un módulo (no las borra el hueco del interior)
var details: Node3D          # todo lo que hay adentro
var ext_inner: CSGCombiner3D   # lo que se le quita por dentro a la copia exterior
var ext_shells: CSGCombiner3D  # copia del casco por fuera, iluminada por el planeta / sol
var outside: Node3D          # paneles solares, antenas y demás cosas de afuera
var door_pivot: Node3D       # bisagra de la compuerta de la esclusa
var door_open := 0.0         # 0 = cerrada, 1 = abierta
var used_dirs := {}          # qué salidas de cada nodo ya tienen módulo
var vents := []              # rejillas que se deslizan al acercarte: [media rejilla, centro del hueco, posición cerrada, hacia dónde se corre]
var zones := []              # el espacio de adentro, como tubos: [inicio, fin, radio] (para saber si estás afuera)

# Materiales realistas (texturas en texturas/, hechas con herramientas/generar_texturas.py)
var m := {}
var glows := {}             # material que brilla -> su brillo normal (para el apagón)
var apagon := false          # true = se fue la luz: solo alumbra lo de afuera


func _ready() -> void:
	for c in get_children():
		c.free()
	rng.seed = 7  # misma "suerte" siempre: la estación sale igual cada vez
	used_dirs.clear()
	vents.clear()
	zones.clear()
	_make_materials()
	_build_station()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var t := Time.get_ticks_msec() / 1000.0
	# La compuerta de la esclusa se abre sola cuando te acercas.
	var player := get_tree().get_first_node_in_group("jugador") as Node3D
	if door_pivot and player:
		# Centro del hueco (fijo): si usamos el centro de la puerta, se mueve al abrirse y la puerta se vuelve a cerrar.
		var center: Vector3 = door_pivot.global_transform * Vector3(-1.1, 0, 0)
		var want := 1.0 if player.global_position.distance_to(center) < 3.5 else 0.0
		if not Engine.is_editor_hint() and want != door_open and (door_open == 0.0 or door_open == 1.0):
			Sonido.play("puerta")  # empieza a abrirse o a cerrarse
		door_open = move_toward(door_open, want, delta * 1.2)
		door_pivot.rotation.y = smoothstep(0.0, 1.0, door_open) * deg_to_rad(105.0)
	for v in vents:
		var near: bool = player != null and player.global_position.distance_to(v[1]) < 2.2
		var grille: Node3D = v[0]
		grille.position.x = move_toward(grille.position.x, v[2].x + (v[3] if near else 0.0), delta * 1.5)
	for l in get_tree().get_nodes_in_group("luz_especial"):
		if l.has_meta("pulse"):
			l.light_energy = 0.35 + 0.3 * sin(t * (8.0 if door_open > 0.0 else 2.5))
		elif l.has_meta("blink"):
			var on := fmod(t + float(l.get_meta("blink")), 1.6) < 0.15
			l.light_energy = 1.5 if on else 0.0
			l.get_child(0).visible = on
		elif l.has_meta("flicker"):
			# Un foco viejo que falla de vez en cuando.
			l.light_energy = 0.0 if fmod(t, 4.3) > 3.9 and fmod(t * 13.0, 1.0) > 0.4 else 1.6


func _build_station() -> void:
	var hull := CSGCombiner3D.new()
	hull.name = "Casco"
	hull.use_collision = true
	add_child(hull)
	shells = CSGCombiner3D.new()
	interior = CSGCombiner3D.new()
	interior.operation = CSGShape3D.OPERATION_SUBTRACTION
	holes = CSGCombiner3D.new()
	holes.operation = CSGShape3D.OPERATION_SUBTRACTION
	hull.add_child(shells)
	hull.add_child(interior)
	walls = CSGCombiner3D.new()
	hull.add_child(walls)
	hull.add_child(holes)
	details = Node3D.new()
	details.name = "Detalles"
	add_child(details)
	# El casco de afuera es una copia un poquito más grande que solo ilumina la luz del espacio
	# (capa 2). Así la luz del planeta no se cuela por las paredes hacia adentro.
	var ext := CSGCombiner3D.new()
	ext.name = "CascoExterior"
	ext.layers = 2
	ext.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED  # que no se cuele el sol por las paredes
	ext.material_override = m.hull
	add_child(ext)
	ext_shells = CSGCombiner3D.new()
	ext.add_child(ext_shells)
	# Por dentro se le resta el casco original: queda solo una piel delgada.
	# Si fuera sólida, en los túneles de las ventanas se encimaban dos paredes y parpadeaban.
	ext_inner = CSGCombiner3D.new()
	ext_inner.operation = CSGShape3D.OPERATION_SUBTRACTION
	ext.add_child(ext_inner)
	outside = Node3D.new()
	outside.name = "Exterior"
	add_child(outside)

	var n1 := Vector3.ZERO
	var n2 := Vector3(0, 0, 1.8 + 8.0 + 1.8)
	var n3 := Vector3(0, 0, -(1.8 + 6.0 + 1.8))
	_node("NODO 1", n1)
	_node("NODO 2", n2)
	_node("NODO 3", n3)

	# _module(letrero, nodo de salida, dirección, largo, ventanas (metros desde el inicio), tipo, llega a otro nodo)
	_module("LAB-1", n1, Vector3.BACK, 8.0, [1.5, 4.5, 6.5], "laboratorio", "NODO 2")
	_module("HAB", n1, Vector3.FORWARD, 6.0, [2.0, 4.0], "habitacion", "NODO 3")
	_module("ESCLUSA", n1, Vector3.LEFT, 3.0, [], "esclusa")
	_module("COCINA", n1, Vector3.UP, 4.0, [2.0], "cocina")
	_module("CUPULA", n2, Vector3.RIGHT, 1.6, [], "cupula")
	_module("ALMACEN", n2, Vector3.LEFT, 5.0, [], "almacen")
	_module("INVERNADERO", n2, Vector3.BACK, 7.0, [1.5, 3.5, 5.5], "invernadero")
	_module("GIMNASIO", n2, Vector3.DOWN, 4.0, [2.0], "gimnasio")
	_module("COMMS", n2, Vector3.UP, 3.5, [], "comms")
	# Nodo 3: la parte nueva. El puente (con la terminal de misiones), el taller y,
	# detrás de una rendija, los dormitorios.
	_module("PUENTE", n3, Vector3.FORWARD, 6.0, [2.0, 4.0], "puente")
	_module("TALLER", n3, Vector3.LEFT, 4.5, [2.5], "taller")
	_module("DORMITORIOS", n3, Vector3.DOWN, 5.0, [], "dormitorio")
	_closed_hatches([n1, n2, n3])
	_exterior(n1, n2)
	# Los mismos huecos (ventanas, compuerta) se recortan también del casco de afuera.
	var ext_holes := holes.duplicate()
	ext.add_child(ext_holes)
	for v in outside.find_children("*", "VisualInstance3D", true, false):
		v.layers = 2


# ---------------------------------------------------------------- nodos y módulos

func _node(label_text: String, pos: Vector3) -> void:
	used_dirs[pos] = []
	zones.append([pos, pos, NODE_R])
	_csg_sphere(shells, NODE_R + 0.5, pos, m.hidden)
	_csg_sphere(interior, NODE_R, pos, m.wall)
	var hub := Node3D.new()
	hub.name = label_text.replace(" ", "")
	hub.position = pos
	details.add_child(hub)
	_haze(hub, Vector3.ZERO, Vector3.ONE * NODE_R * 2.0, RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID)
	_light(hub, Vector3(0, 0.6, 0), Color(1.0, 0.97, 0.93), 1.2, 5.0)


## Un módulo es un tubo que sale de un nodo hacia "dir".
func _module(label_text: String, from: Vector3, dir: Vector3, length: float, windows: Array, kind: String, to_node := "") -> void:
	used_dirs[from].append(dir)
	zones.append([from + dir * 1.8, from + dir * (1.8 + length), R_IN])
	if to_node:
		used_dirs[from + dir * (1.8 + length + 1.8)].append(-dir)
	var root := Node3D.new()
	root.name = label_text
	root.set_meta("largo", length)  # las misiones lo usan para repartir cosas a lo largo del módulo
	details.add_child(root)
	# El módulo se construye a lo largo de +Z y luego se gira hacia "dir".
	var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	root.transform = Transform3D(Basis.looking_at(-dir, up), from + dir * 1.8)
	var xf := root.transform

	_haze(root, Vector3(0, 0, length / 2.0), Vector3(2.6, 2.6, length + 1.0), RenderingServer.FOG_VOLUME_SHAPE_BOX)
	var capped := kind != "cupula" and to_node == ""
	# Los tubos empiezan un poco dentro del nodo para que la unión quede bien sellada.
	_csg_tube(shells, R_OUT, -0.6, length + (0.3 if capped else 0.0), xf, m.hidden)
	_csg_tube(interior, R_IN, -0.6, length + (0.6 if to_node else 0.0), xf, m.wall)

	# Marcos de escotilla en las puntas, con franjas de advertencia.
	_hatch_frame(root, 0.35)
	if capped or to_node:
		_hatch_frame(root, length - 0.1)
	# Letrero en la entrada, para saber a dónde vas.
	# Va pegado al marco de la escotilla (antes flotaba en el aire en módulos cortos como la cúpula).
	_box(root, Vector3(0.9, 0.16, 0.03), Vector3(0, 1.45, 0.24), m.panel)
	_sign(root, label_text, Vector3(0, 1.45, 0.22), Vector3(0, PI, 0), 30, Color(0.15, 0.18, 0.25))
	if to_node:
		_box(root, Vector3(0.9, 0.16, 0.03), Vector3(0, 1.45, length - 0.21), m.panel)
		_sign(root, to_node, Vector3(0, 1.45, length - 0.23), Vector3(0, PI, 0), 30, Color(0.15, 0.18, 0.25))

	# Ventanas redondas a los lados, centradas en un panel.
	var window_z: Array[float] = []
	for w in windows:
		var wz := 1.075 + roundf(w - 1.075)
		window_z.append(wz)
		for side in [-1.0, 1.0]:
			_porthole(root, xf, Vector3(side, 0, 0), wz, 0.33)

	# Paneles por dentro: arriba, abajo y a los lados (menos donde hay ventana).
	var z := 0.6
	var end_z := length - (0.4 if capped or to_node else -0.2)
	if kind == "cupula":
		end_z = length - 0.1
	var index := 0
	while z + 0.95 <= end_z:
		var center := z + 0.475
		var near_window := false
		for wz in window_z:
			if absf(wz - center) < 0.3:
				near_window = true
		_rack(root, Vector3.UP, center, kind, "%s%d" % [label_text.left(1), index * 4 + 1])
		_rack(root, Vector3.DOWN, center, kind, "%s%d" % [label_text.left(1), index * 4 + 2])
		if near_window:
			_window_frame_panels(root, center)
		else:
			_rack(root, Vector3.LEFT, center, kind, "%s%d" % [label_text.left(1), index * 4 + 3])
			_rack(root, Vector3.RIGHT, center, kind, "%s%d" % [label_text.left(1), index * 4 + 4])
		z += 1.0
		index += 1
	var run_end := z - 0.05
	if run_end > 1.5:
		_corners(root, 0.6, run_end, kind)
		_rails(root, 0.6, run_end)

	# Luces del techo.
	var light_color := Color(1.0, 0.97, 0.93)  # luz LED, casi blanca
	match kind:
		"invernadero": light_color = Color(1.0, 0.45, 0.9)
		"puente": light_color = Color(0.6, 1.0, 0.7)
		"dormitorio": light_color = Color(1.0, 0.75, 0.5)
		"comms": light_color = Color(0.6, 0.8, 1.0)
		"almacen": light_color = Color(0.95, 0.85, 0.6)
	var lz := 1.2
	var count := 0
	while lz < length - 0.3:
		var l := _light(root, Vector3(0, 0.95, lz), light_color, 1.6, 5.0)
		# La lámpara: un panel de luz en el techo.
		_box(root, Vector3(0.5, 0.025, 0.3), Vector3(0, RACK - 0.005, lz), Vector3.ZERO, m.ceiling_lamp)
		if kind == "almacen" and count == 1:
			l.set_meta("flicker", true)
			l.add_to_group("luz_especial")
		lz += 2.5
		count += 1

	match kind:
		"laboratorio": _lab_extras(root, length)
		"habitacion": _house_extras(root, length)
		"puente":
			_end_window(root, xf, length, 0.9)
			_bridge_extras(root, length)
		"taller": _workshop_extras(root, length)
		"dormitorio":
			_end_window(root, xf, length, 0.4)
			_dorm_extras(root, xf, length)
		"cupula": _cupola(root, xf, length)
		"esclusa": _airlock(root, length)
		"cocina": _kitchen_extras(root, length)
		"almacen": _storage_extras(root, length)
		"invernadero":
			_end_window(root, xf, length, 0.6)
			_greenhouse_extras(root, length)
		"gimnasio": _gym_extras(root, length)
		"comms": _comms_extras(root, length)


## En las salidas de los nodos que no llevan a ningún lado ponemos escotillas cerradas.
func _closed_hatches(nodes: Array) -> void:
	for pos in nodes:
		for d in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			if d in used_dirs[pos]:
				continue
			var hatch := Node3D.new()
			hatch.position = pos + d * (NODE_R - 0.12)
			hatch.basis = _basis_y_to(-d)
			details.add_child(hatch)
			_cyl(hatch, 0.75, 0.1, Vector3.ZERO, Vector3.ZERO, m.metal)
			_cyl(hatch, 0.6, 0.12, Vector3(0, 0.01, 0), Vector3.ZERO, m.panel)
			var wheel := _ring(hatch, Vector3(0, 0.1, 0), 0.2, 0.25, m.dark)
			wheel.rotation = Vector3.ZERO
			_sign(hatch, "NO ABRIR", Vector3(0, 0.08, 0.4), Vector3(-PI / 2, 0, 0), 24, Color(0.7, 0.1, 0.05))


# ---------------------------------------------------------------- zonas especiales

func _cupola(root: Node3D, xf: Transform3D, length: float) -> void:
	# Domo con ventanas grandes, al final del módulo, mirando al planeta.
	var c := xf * Vector3(0, 0, length)
	_csg_sphere(shells, R_OUT, c, m.hidden)
	_csg_sphere(interior, R_IN, c, m.wall)
	var dirs: Array[Vector3] = [Vector3(0, 0, 1)]
	for i in 6:
		var a := TAU * i / 6.0
		dirs.append(Vector3(cos(a) * 0.82, sin(a) * 0.82, 0.57).normalized())
	for i in dirs.size():
		var d: Vector3 = dirs[i]
		var hole := CSGCylinder3D.new()
		hole.radius = 0.62 if i == 0 else 0.48
		hole.height = 1.2
		hole.sides = 48
		hole.material = m.metal
		hole.transform = xf * Transform3D(_basis_y_to(d), Vector3(0, 0, length) + d * 1.75)
		holes.add_child(hole)
		var frame := _ring(root, Vector3(0, 0, length) + d * 1.6, hole.radius, hole.radius + 0.1, m.metal)
		frame.basis = _basis_y_to(d)
	# Vidrio: media esfera transparente sin la "tapa" plana, para que puedas entrar al domo.
	var sm := SphereMesh.new()
	sm.radius = 1.75
	sm.height = 1.75
	sm.is_hemisphere = true
	sm.radial_segments = 64
	sm.rings = 16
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
	glass.material_override = m.glass
	glass.position = Vector3(0, 0, length)
	glass.rotation = Vector3(PI / 2, 0, 0)
	root.add_child(glass)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var dome_shape := ConcavePolygonShape3D.new()
	dome_shape.set_faces(dome_faces)
	dome_shape.backface_collision = true
	shape.shape = dome_shape
	body.add_child(shape)
	glass.add_child(body)
	# Consola para mirar el planeta.
	_box(root, Vector3(1.4, 0.35, 0.5), Vector3(0, -1.15, length - 0.3), Vector3(-0.4, 0, 0), m.panel, true)
	for i in 3:
		_box(root, Vector3(0.36, 0.02, 0.22), Vector3(-0.45 + i * 0.45, -0.97, length - 0.2), Vector3(-0.4 + PI / 2, 0, 0), m.screen_blue if i != 1 else m.screen_green)
	_sign(root, "NO TE DUERMAS AQUI", Vector3(0, -0.95, length - 0.48), Vector3(-0.4, PI, 0), 18, Color(0.2, 0.2, 0.25))
	_light(root, Vector3(0, -0.8, length - 0.4), Color(0.5, 0.7, 1.0), 0.3, 2.5)


func _airlock(root: Node3D, length: float) -> void:
	# Hueco en la tapa del módulo: la salida al espacio.
	var hole := CSGCylinder3D.new()
	hole.radius = 1.0
	hole.height = 1.0
	hole.sides = 48
	hole.material = m.metal
	hole.transform = root.transform * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, length + 0.15))
	holes.add_child(hole)
	# Compuerta redonda con volante y franjas de advertencia. Gira hacia afuera sobre una bisagra.
	door_pivot = Node3D.new()
	door_pivot.name = "Bisagra"
	door_pivot.position = Vector3(1.1, 0, length - 0.05)
	root.add_child(door_pivot)
	var door := StaticBody3D.new()  # AnimatableBody no seguía a la bisagra: su choque se quedaba en el hueco
	door.name = "Compuerta"
	door.position = Vector3(-1.1, 0, 0)
	door_pivot.add_child(door)
	var door_shape := CollisionShape3D.new()
	var dcs := CylinderShape3D.new()
	dcs.radius = 1.1
	dcs.height = 0.16
	door_shape.shape = dcs
	door_shape.rotation = Vector3(PI / 2, 0, 0)
	door.add_child(door_shape)
	_cyl(door, 1.1, 0.12, Vector3.ZERO, Vector3(PI / 2, 0, 0), m.stripes)
	_cyl(door, 0.85, 0.14, Vector3(0, 0, -0.02), Vector3(PI / 2, 0, 0), m.panel)
	var wheel := _ring(door, Vector3(0, 0, -0.18), 0.28, 0.34, m.dark)
	wheel.rotation = Vector3(PI / 2, 0, 0)
	for a in [0.0, PI / 3, 2 * PI / 3]:
		_box(door, Vector3(0.6, 0.04, 0.04), Vector3(0, 0, -0.18), Vector3(0, 0, a), m.dark)
	_sign(door, "ESCLUSA", Vector3(0, 0.6, -0.1), Vector3(0, PI, 0), 48, Color(0.85, 0.1, 0.05))
	_sign(door, "SE ABRE AL ACERCARTE\nNO TE SUELTES AFUERA", Vector3(0, -0.55, -0.1), Vector3(0, PI, 0), 22, Color(0.15, 0.15, 0.2))
	_box(root, Vector3(0.25, 0.08, 0.08), Vector3(0, 1.15, length - 0.5), Vector3.ZERO, m.red_light)
	var red := _light(root, Vector3(0, 0.95, length - 0.6), Color(1, 0.1, 0.05), 0.4, 2.5)
	red.set_meta("pulse", true)
	red.add_to_group("luz_especial")
	# Trajes espaciales colgados a los lados.
	for side in [-1.0, 1.0]:
		var suit := Node3D.new()
		suit.position = Vector3(side * 0.85, 0, 1.0)
		suit.rotation = Vector3(0, -side * PI / 2, 0)
		suit.scale = Vector3.ONE * 0.8
		root.add_child(suit)
		_capsule(suit, 0.24, 0.9, Vector3(0, -0.05, 0), Vector3.ZERO, m.fabric_white)
		_sphere(suit, 0.17, Vector3(0, 0.55, 0), m.panel)
		_sphere(suit, 0.12, Vector3(0, 0.55, 0.08), m.visor)
		_capsule(suit, 0.07, 0.6, Vector3(0.3, 0.05, 0), Vector3(0, 0, 0.2), m.fabric_white)
		_capsule(suit, 0.07, 0.6, Vector3(-0.3, 0.05, 0), Vector3(0, 0, -0.2), m.fabric_white)
		_box(suit, Vector3(0.36, 0.45, 0.16), Vector3(0, 0.05, -0.22), Vector3.ZERO, m.metal)
		_box(suit, Vector3(0.1, 0.06, 0.02), Vector3(-0.08, 0.2, 0.21), Vector3.ZERO, m.blue if side > 0 else m.red)


func _lab_extras(root: Node3D, length: float) -> void:
	# Cables que corren por una esquina.
	for i in 3:
		_cyl(root, 0.025, length - 1.0, Vector3(0.95 + i * 0.05, 0.95 - i * 0.05, length / 2.0), Vector3(PI / 2, 0, 0), [m.dark, m.red, m.blue][i])
	# Caja de guantes: una caja con frente de vidrio y dos agujeros para las manos.
	var gb := Node3D.new()
	gb.position = Vector3(-0.85, 0, 3.0)
	gb.rotation = Vector3(0, PI / 2, 0)
	root.add_child(gb)
	_box(gb, Vector3(0.8, 0.55, 0.45), Vector3.ZERO, Vector3.ZERO, m.panel, true)
	_box(gb, Vector3(0.7, 0.4, 0.02), Vector3(0, 0.02, 0.23), Vector3.ZERO, m.glass)
	for x in [-0.18, 0.18]:
		_cyl(gb, 0.08, 0.03, Vector3(x, -0.05, 0.24), Vector3(PI / 2, 0, 0), m.dark)
	_sign(gb, "MUESTRAS", Vector3(0, 0.3, 0.24), Vector3.ZERO, 20, Color(0.2, 0.2, 0.3))
	# Tubos de muestras de colores.
	for i in 6:
		_cyl(root, 0.025, 0.12, Vector3(0.2 - i * 0.07, -RACK + 0.08, 5.5), Vector3.ZERO, [m.red, m.blue, m.leaf, m.rail][i % 4])
	_floating_tablet(root.transform * Vector3(0.2, 0.3, 2.0))
	_floating_bag(root.transform * Vector3(-0.3, -0.5, 6.0), Vector3(0.1, -0.3, 0.2))


func _house_extras(root: Node3D, length: float) -> void:
	# Sacos de dormir amarrados a la pared, cada uno con el nombre de su dueño.
	var crew := [["KOVAC", m.bag_blue], ["IBARRA", m.bag_red], ["OKAFOR", m.bag_blue]]
	for i in crew.size():
		var z := 1.0 + i * 1.6
		if i == 1:
			z = 2.6
		var side := -1.0 if i != 1 else 1.0
		var bag := _capsule(root, 0.3, 1.6, Vector3(side * 0.98, 0, z), Vector3.ZERO, crew[i][1])
		bag.scale = Vector3(0.45, 1, 1)
		_box(root, Vector3(0.03, 0.04, 0.62), Vector3(side * 0.85, 0.3, z), Vector3.ZERO, m.dark)
		_box(root, Vector3(0.03, 0.04, 0.62), Vector3(side * 0.85, -0.3, z), Vector3.ZERO, m.dark)
		_sign(root, crew[i][0], Vector3(side * 0.83, 0.62, z), Vector3(0, -side * PI / 2, 0), 20, Color(0.9, 0.9, 0.85))
		_box(root, Vector3(0.02, 0.1, 0.12), Vector3(side * 0.9, 0.8, z + 0.4), Vector3.ZERO, m.lamp)
	# Una foto pegada con cinta y una nota.
	_box(root, Vector3(0.01, 0.12, 0.16), Vector3(-1.17, 0.35, 4.6), Vector3.ZERO, m.photo)
	_box(root, Vector3(0.01, 0.03, 0.06), Vector3(-1.16, 0.42, 4.6), Vector3(0.3, 0, 0), m.tape)
	_box(root, Vector3(0.01, 0.12, 0.12), Vector3(1.17, 0.3, 1.3), Vector3(0.1, 0, 0), m.note)
	_sign(root, "LLAMAR\nA MAMA\nEL DOMINGO", Vector3(1.155, 0.3, 1.3), Vector3(0.1, -PI / 2, 0), 9, Color(0.15, 0.15, 0.3))
	_floating_duck(root.transform * Vector3(0.1, 0.2, 3.3))
	_floating_bag(root.transform * Vector3(0.3, -0.4, 4.5), Vector3(0.3, 0.1, -0.2))


func _kitchen_extras(root: Node3D, length: float) -> void:
	# Mesa en medio con correas, bolsitas de comida pegadas con velcro y un horno.
	_box(root, Vector3(0.7, 0.06, 0.9), Vector3(0, -0.6, 2.0), Vector3.ZERO, m.metal, true)
	_box(root, Vector3(0.08, 0.55, 0.08), Vector3(0, -0.9, 2.0), Vector3.ZERO, m.metal)
	for i in 8:
		var food := _box(root, Vector3(0.02, 0.14, 0.1), Vector3(1.18, 0.35 - (i / 4) * 0.25, 0.9 + (i % 4) * 0.15), Vector3(0, 0, rng.randf_range(-0.1, 0.1)), [m.food_a, m.food_b][i % 2])
	_box(root, Vector3(0.5, 0.3, 0.02), Vector3(-1.18, 0.3, 3.2), Vector3(0, PI / 2, 0), m.oven)
	_sign(root, "COCINA\nLIMPIA LO QUE FLOTE", Vector3(0, RACK - 0.02, 1.4), Vector3(PI / 2, 0, PI), 20, Color(0.2, 0.15, 0.1))
	for i in 3:
		_floating_food(root.transform * Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.4), 1.5 + i * 0.6))


func _storage_extras(root: Node3D, length: float) -> void:
	# Bolsas de carga apiladas y una red que las detiene.
	for i in 10:
		var z := 0.9 + i * 0.4
		_box(root, Vector3(0.45, 0.35, 0.38), Vector3(0.7 * (1 if i % 2 else -1), -0.75, z), Vector3(0, rng.randf_range(-0.3, 0.3), 0), m.fabric, true)
	for i in 6:
		_box(root, Vector3(0.02, 0.9, 0.02), Vector3(0.45, -0.6, 1.0 + i * 0.6), Vector3.ZERO, m.dark)
	_box(root, Vector3(0.02, 0.02, 3.4), Vector3(0.45, -0.2, 2.5), Vector3.ZERO, m.dark)
	_box(root, Vector3(0.5, 0.5, 0.5), Vector3(-0.6, 0.6, 3.6), Vector3(0.1, 0.3, 0), m.metal, true)
	_sign(root, "QUIEN SE COMIO\nMIS GALLETAS?", Vector3(-0.34, 0.6, 3.6), Vector3(0, -PI / 2 + 0.3, 0), 14, Color(0.6, 0.1, 0.1))
	_floating_bag(root.transform * Vector3(0.2, 0.3, 2.0), Vector3(0.05, 0.2, 0.1))
	_floating_bag(root.transform * Vector3(-0.3, 0.0, 4.0), Vector3(0.2, -0.1, 0.05))


func _greenhouse_extras(root: Node3D, length: float) -> void:
	_sign(root, "NO TOCAR LOS TOMATES\n- IBARRA", Vector3(1.17, 0.0, 6.4), Vector3(0, -PI / 2, 0), 16, Color(0.9, 0.9, 0.8))
	# Bolsa de agua y una regadera flotando.
	_floating_bag(root.transform * Vector3(0.0, 0.3, 2.5), Vector3(0.1, 0.05, 0.1))


func _gym_extras(root: Node3D, length: float) -> void:
	# Caminadora con arnés de ligas (sin gravedad hay que amarrarse para correr).
	_box(root, Vector3(0.7, 0.12, 1.4), Vector3(0, -RACK + 0.06, 2.0), Vector3.ZERO, m.metal, true)
	_box(root, Vector3(0.6, 0.02, 1.3), Vector3(0, -RACK + 0.13, 2.0), Vector3.ZERO, m.dark)
	for x in [-0.25, 0.25]:
		_cyl(root, 0.012, 1.0, Vector3(x, -0.65, 2.0), Vector3(0, 0, x * 0.4), m.rail)
	# Bicicleta fija pegada a la pared.
	var bike := Node3D.new()
	bike.position = Vector3(1.0, 0, 3.3)
	bike.rotation = Vector3(0, 0, PI / 2)
	root.add_child(bike)
	_cyl(bike, 0.22, 0.06, Vector3(0, 0.1, 0), Vector3.ZERO, m.dark)
	_box(bike, Vector3(0.08, 0.5, 0.08), Vector3(0, -0.2, 0), Vector3.ZERO, m.metal)
	_box(bike, Vector3(0.22, 0.05, 0.12), Vector3(0, -0.45, 0), Vector3.ZERO, m.dark)
	_sign(root, "30 MIN DIARIOS\nO TUS HUESOS LLORAN", Vector3(-1.17, 0.4, 2.0), Vector3(0, PI / 2, 0), 16, Color(0.2, 0.2, 0.3))
	var towel := _rigid(root.transform * Vector3(0.2, 0.2, 1.2), Vector3(0.3, 0.2, 0.1), 0.3, Vector3(0.5, 0.04, 0.3))
	_box(towel, Vector3(0.5, 0.04, 0.3), Vector3.ZERO, m.bag_red)


func _comms_extras(root: Node3D, length: float) -> void:
	# Pantalla grande con el mapa de la estación, radio y audífonos.
	_box(root, Vector3(0.02, 0.5, 0.7), Vector3(-1.17, 0.1, 1.7), Vector3.ZERO, m.map)
	_sign(root, "MAPA", Vector3(-1.15, 0.42, 1.7), Vector3(0, PI / 2, 0), 18, Color(0.5, 0.9, 1.0))
	for i in 4:
		_cyl(root, 0.035, 0.05, Vector3(1.17, -0.2, 1.3 + i * 0.15), Vector3(0, 0, PI / 2), m.dark)
	_box(root, Vector3(0.02, 0.12, 0.5), Vector3(1.18, 0.05, 1.5), Vector3.ZERO, m.screen_green)
	_sign(root, "DIA 214\nSIN NOTICIAS DE CASA", Vector3(1.15, 0.3, 2.6), Vector3(0, -PI / 2, 0), 16, Color(0.3, 1.0, 0.5))
	_ring(root, Vector3(0.6, 0.5, 2.3), 0.12, 0.15, m.dark)


func _bridge_extras(root: Node3D, length: float) -> void:
	# La terminal de misiones: consola al fondo, bajo la ventana grande, con pantalla verde.
	var z := length - 0.55
	_box(root, Vector3(1.6, 0.5, 0.6), Vector3(0, -0.95, z), Vector3(-0.3, 0, 0), m.panel, true)
	_box(root, Vector3(1.1, 0.75, 0.08), Vector3(0, -0.25, z + 0.1), Vector3(-0.25, 0, 0), m.dark)
	var screen := _box(root, Vector3(1.0, 0.65, 0.02), Vector3(0, -0.25, z + 0.05), Vector3(-0.25, 0, 0), m.terminal, true)
	screen.name = "Terminal"
	# La pantalla se puede usar: las misiones buscan este grupo.
	screen.get_child(0).add_to_group("terminal")
	var text := _sign(screen, "", Vector3(0, 0, -0.02), Vector3(0, PI, 0), 30, Color(0.4, 1.0, 0.5))
	text.name = "Texto"
	text.add_to_group("terminal_texto")
	for i in 6:
		_box(root, Vector3(0.08, 0.03, 0.08), Vector3(-0.6 + i * 0.24, -0.66, z - 0.2), Vector3(-0.3, 0, 0), [m.red, m.rail, m.blue][i % 3])
	_light(root, Vector3(0, -0.4, z - 0.6), Color(0.3, 1.0, 0.45), 0.6, 3.0)
	# Silla del comandante, con correas para no salir flotando.
	_box(root, Vector3(0.6, 0.12, 0.6), Vector3(0, -0.85, z - 1.6), Vector3.ZERO, m.fabric, true)
	_box(root, Vector3(0.6, 0.8, 0.12), Vector3(0, -0.45, z - 1.95), Vector3(0.2, 0, 0), m.fabric, true)
	_box(root, Vector3(0.05, 0.02, 0.6), Vector3(0.15, -0.78, z - 1.6), Vector3.ZERO, m.rail)
	_box(root, Vector3(0.05, 0.02, 0.6), Vector3(-0.15, -0.78, z - 1.6), Vector3.ZERO, m.rail)
	_sign(root, "PUENTE DE MANDO", Vector3(0, RACK - 0.02, z - 0.6), Vector3(PI / 2, 0, PI), 24, Color(0.1, 0.35, 0.15))


func _workshop_extras(root: Node3D, length: float) -> void:
	# Banco de trabajo con tornillo y herramientas pegadas a un tablero.
	_box(root, Vector3(1.2, 0.08, 0.7), Vector3(0, -0.85, 1.6), Vector3.ZERO, m.metal, true)
	_box(root, Vector3(0.2, 0.15, 0.15), Vector3(0.4, -0.75, 1.6), Vector3.ZERO, m.blue)
	_box(root, Vector3(0.02, 0.6, 1.0), Vector3(1.17, 0.2, 3.2), Vector3.ZERO, m.vent)
	for i in 5:
		_box(root, Vector3(0.03, 0.25, 0.05), Vector3(1.15, 0.2, 2.85 + i * 0.17), Vector3(0, 0, 0.3 * (i % 2)), [m.red, m.rail, m.dark][i % 3])
	_sign(root, "DEVUELVE LO QUE\nTE PRESTES", Vector3(-1.15, 0.3, 2.8), Vector3(0, PI / 2, 0), 16, Color(0.6, 0.1, 0.1))


func _dorm_extras(root: Node3D, xf: Transform3D, length: float) -> void:
	# La entrada es una rendija: una pared con un hueco chico tapado por una rejilla que se corre.
	var wall := CSGCylinder3D.new()
	wall.radius = R_IN + 0.05
	wall.height = 0.12
	wall.sides = 64
	wall.material = m.panel2
	wall.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 0.55))
	walls.add_child(wall)
	var gap := CSGBox3D.new()
	gap.size = Vector3(1.5, 1.5, 0.4)  # el astronauta mide 1.2 m: tiene que caber
	gap.transform = xf * Transform3D(Basis(), Vector3(0, 0, 0.55))
	holes.add_child(gap)
	# Dos mitades que se abren hacia los lados (una sola se salía por el casco).
	for side in [-1.0, 1.0]:
		var half := _box(root, Vector3(0.8, 1.6, 0.04), Vector3(side * 0.4, 0, 0.45), Vector3.ZERO, m.vent, true)
		vents.append([half, xf * Vector3(0, 0, 0.45), half.position, side * 0.75])
	_floating_duck(xf * Vector3(-0.2, 0.3, length - 1.2))


## Una litera metida en la pared: marco, colchón con cobija, almohada y cortina.
func _bunk(holder: Node3D, face: float, code: String) -> void:
	var y := face - 0.01
	_box(holder, Vector3(1.0, 0.3, 0.95), Vector3(0, face + 0.15, 0), Vector3.ZERO, m.panel2, true)
	_box(holder, Vector3(0.85, 0.06, 0.8), Vector3(0, y - 0.03, 0), Vector3.ZERO, m.bag_blue if rng.randf() < 0.5 else m.bag_red)
	_box(holder, Vector3(0.25, 0.08, 0.5), Vector3(0.3, y - 0.08, 0), Vector3.ZERO, m.fabric_white)
	_box(holder, Vector3(0.04, 0.2, 0.9), Vector3(-0.45, y - 0.1, 0), Vector3.ZERO, m.fabric)
	_box(holder, Vector3(0.1, 0.02, 0.06), Vector3(0.4, y - 0.01, 0.35), Vector3.ZERO, m.lamp)
	_sign(holder, code, Vector3(0.38, y - 0.005, -0.38), Vector3(PI / 2, 0, PI), 12, Color(0.3, 0.3, 0.35))


## true si el punto está dentro de la estación (en algún nodo o módulo).
func is_inside(p: Vector3) -> bool:
	for z in zones:
		var a: Vector3 = z[0]
		var b: Vector3 = z[1]
		var t := 0.0 if a == b else clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		if p.distance_to(a.lerp(b, t)) < z[2] + 0.4:
			return true
	return false


# ---------------------------------------------------------------- piezas del interior

## Un panel (como los "racks" de la estación real) en una de las cuatro paredes.
func _rack(root: Node3D, side: Vector3, z: float, kind: String, code: String) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(0, 0, z)
	holder.basis = Basis(Vector3.BACK, Vector3.UP.signed_angle_to(side, Vector3.BACK))  # gira el panel hacia su pared
	root.add_child(holder)
	var depth := 0.3
	var face := RACK
	var y := face - 0.01
	if kind == "invernadero":
		# Bandejas de plantas en vez de paneles.
		_box(holder, Vector3(1.0, depth, 0.95), Vector3(0, face + depth / 2.0, 0), Vector3.ZERO, m.metal, true)
		for i in 5:
			var leaf := _box(holder, Vector3(0.22, 0.02, 0.14), Vector3(rng.randf_range(-0.35, 0.35), y - rng.randf_range(0.05, 0.2), rng.randf_range(-0.35, 0.35)), Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)), m.leaf)
		if rng.randf() < 0.4:
			_sphere(holder, 0.04, Vector3(rng.randf_range(-0.3, 0.3), y - 0.15, rng.randf_range(-0.3, 0.3)), m.red)
		return
	if kind == "dormitorio" and (side == Vector3.LEFT or side == Vector3.RIGHT):
		_bunk(holder, face, code)
		return
	var base_mat: Material = m.panel if rng.randf() < 0.7 else m.panel2
	_box(holder, Vector3(1.0, depth, 0.95), Vector3(0, face + depth / 2.0, 0), Vector3.ZERO, base_mat, true)
	_sign(holder, code, Vector3(0.38, y - 0.005, -0.38), Vector3(PI / 2, 0, PI), 12, Color(0.3, 0.3, 0.35))
	var roll := rng.randf()
	if kind == "esclusa":
		roll = 0.95
	elif kind == "almacen":
		roll = 0.6 + roll * 0.3
	if roll < 0.22:  # pantalla
		_box(holder, Vector3(0.45, 0.02, 0.3), Vector3(0, y, 0), Vector3.ZERO, m.dark)
		_box(holder, Vector3(0.4, 0.02, 0.25), Vector3(0, y - 0.005, 0), m.screen_blue if rng.randf() < 0.5 else m.screen_green)
	elif roll < 0.45:  # casillero con manija
		_box(holder, Vector3(0.85, 0.01, 0.01), Vector3(0, y, -0.2), Vector3.ZERO, m.dark)
		_box(holder, Vector3(0.85, 0.01, 0.01), Vector3(0, y, 0.2), Vector3.ZERO, m.dark)
		_box(holder, Vector3(0.25, 0.04, 0.04), Vector3(0, y - 0.02, 0), Vector3.ZERO, m.rail if rng.randf() < 0.5 else m.blue)
	elif roll < 0.6:  # rejilla de ventilación
		_box(holder, Vector3(0.6, 0.02, 0.5), Vector3(0, y, 0), Vector3.ZERO, m.vent)
	elif roll < 0.88:  # bolsas de carga amarradas
		for i in rng.randi_range(1, 3):
			_box(holder, Vector3(rng.randf_range(0.25, 0.4), rng.randf_range(0.15, 0.25), rng.randf_range(0.25, 0.4)), Vector3(-0.3 + i * 0.3, y - 0.1, rng.randf_range(-0.2, 0.2)), Vector3(0, rng.randf_range(-0.2, 0.2), 0), m.fabric, true)
		_box(holder, Vector3(0.9, 0.01, 0.03), Vector3(0, y - 0.21, 0), Vector3.ZERO, m.dark)
	else:  # tablero de botones
		for i in 4:
			for j in 2:
				_box(holder, Vector3(0.06, 0.03, 0.06), Vector3(-0.27 + i * 0.18, y - 0.01, -0.1 + j * 0.2), Vector3.ZERO, [m.red, m.rail, m.blue, m.metal][rng.randi() % 4])
	# De vez en cuando, una calcomanía o una nota de la tripulación.
	if rng.randf() < 0.12:
		_box(holder, Vector3(0.1, 0.005, 0.1), Vector3(-0.3, y - 0.012, 0.25), Vector3(0, rng.randf_range(-0.4, 0.4), 0), m.note)


## Donde hay ventana, en vez de panel ponemos un marco que deja ver hacia afuera.
func _window_frame_panels(root: Node3D, z: float) -> void:
	for side in [-1.0, 1.0]:
		for dz in [-0.41, 0.41]:
			_box(root, Vector3(0.3, 1.0, 0.16), Vector3(side * (RACK + 0.15), 0, z + dz), Vector3.ZERO, m.panel, true)
		for dy in [-0.42, 0.42]:
			_box(root, Vector3(0.3, 0.16, 0.56), Vector3(side * (RACK + 0.15), dy, z), Vector3.ZERO, m.panel, true)


## Esquinas en diagonal: hacen que el pasillo sea octagonal. Algunas llevan tira de luz.
func _corners(root: Node3D, z0: float, z1: float, kind: String) -> void:
	var length := z1 - z0
	var strip: Material = m.strip_pink if kind == "invernadero" else m.strip
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var p := Vector3(cos(a), sin(a), 0) * 1.32
		_box(root, Vector3(0.95, 0.05, length), Vector3(p.x, p.y, (z0 + z1) / 2.0), Vector3(0, 0, a - PI / 2), m.panel2, true)
		if i % 2 == 0:
			var lp := Vector3(cos(a), sin(a), 0) * 1.29
			_box(root, Vector3(0.07, 0.02, length - 0.4), Vector3(lp.x, lp.y, (z0 + z1) / 2.0), Vector3(0, 0, a - PI / 2), strip)


## Barandales amarillos a lo largo del módulo, en los paneles de arriba y abajo.
func _rails(root: Node3D, z0: float, z1: float) -> void:
	for y in [RACK - 0.08, -(RACK - 0.08)]:
		for x in [-0.35, 0.35]:
			_cyl(root, 0.022, z1 - z0 - 0.3, Vector3(x, y, (z0 + z1) / 2.0), Vector3(PI / 2, 0, 0), m.rail)
			var z := z0 + 0.3
			while z < z1 - 0.2:
				_cyl(root, 0.015, 0.08, Vector3(x, y + signf(y) * 0.04, z), Vector3.ZERO, m.metal)
				z += 1.2


## Marco de escotilla: un aro gris con franjas amarillas y negras.
func _hatch_frame(root: Node3D, z: float) -> void:
	_ring(root, Vector3(0, 0, z), 1.42, 1.6, m.metal)
	_ring(root, Vector3(0, 0, z + 0.12), 1.38, 1.5, m.stripes)


func _porthole(root: Node3D, xf: Transform3D, side: Vector3, z: float, r: float) -> void:
	var hole := CSGCylinder3D.new()
	hole.radius = r
	hole.height = 1.0
	hole.sides = 40
	hole.material = m.metal
	hole.transform = xf * Transform3D(Basis(Vector3.BACK, PI / 2), side * 1.75 + Vector3(0, 0, z))
	holes.add_child(hole)
	var glass := _cyl(root, r + 0.02, 0.02, side * 1.7 + Vector3(0, 0, z), Vector3(0, 0, PI / 2), m.glass)
	_static_cylinder(glass, r + 0.02, 0.05)
	var frame := _ring(root, side * 1.6 + Vector3(0, 0, z), r, r + 0.08, m.metal)
	frame.rotation = Vector3(0, 0, PI / 2)


func _end_window(root: Node3D, xf: Transform3D, length: float, r: float) -> void:
	var hole := CSGCylinder3D.new()
	hole.radius = r
	hole.height = 1.0
	hole.sides = 48
	hole.material = m.metal
	hole.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, length + 0.15))
	holes.add_child(hole)
	var glass := _cyl(root, r + 0.02, 0.02, Vector3(0, 0, length + 0.15), Vector3(PI / 2, 0, 0), m.glass)
	_static_cylinder(glass, r + 0.02, 0.05)
	_ring(root, Vector3(0, 0, length - 0.02), r, r + 0.1, m.metal).rotation = Vector3(PI / 2, 0, 0)


# ---------------------------------------------------------------- afuera de la estación

func _exterior(n1: Vector3, n2: Vector3) -> void:
	# Viga de celosía que sale del Nodo 1 hacia +X, con cuatro alas de paneles solares.
	var truss := Node3D.new()
	truss.name = "Viga"
	truss.position = n1 + Vector3(2.3, 0, 0)
	outside.add_child(truss)
	var tl := 14.0
	for c in [Vector2(-0.4, -0.4), Vector2(0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.4, 0.4)]:
		_box(truss, Vector3(tl, 0.08, 0.08), Vector3(tl / 2.0, c.x, c.y), Vector3.ZERO, m.metal, true)
	var x := 0.0
	while x <= tl:
		for side in [-0.4, 0.4]:
			_box(truss, Vector3(0.06, 0.8, 0.06), Vector3(x, 0, side), Vector3.ZERO, m.metal)
			_box(truss, Vector3(0.06, 0.06, 0.8), Vector3(x, side, 0), Vector3.ZERO, m.metal)
			_box(truss, Vector3(1.75, 0.05, 0.05), Vector3(x + 0.7, 0, side), Vector3(0, 0, 0.52 if side > 0 else -0.52), m.dark)
		x += 1.4
	for wx in [6.0, 11.0]:
		for dir in [-1.0, 1.0]:
			_box(truss, Vector3(0.1, 0.1, 1.0), Vector3(wx, 0, dir * 0.9), Vector3.ZERO, m.metal)
			_box(truss, Vector3(3.2, 0.06, 7.5), Vector3(wx, 0, dir * (1.4 + 3.75)), Vector3(0, 0, 0.15), m.solar, true)
	# Luz verde de navegación en la punta de la viga.
	_blink_light(truss, Vector3(tl + 0.2, 0, 0), Color(0.2, 1.0, 0.3), 0.0)

	# Radiador blanco colgando del Nodo 1 hacia abajo.
	_box(outside, Vector3(0.15, 2.2, 0.15), n1 + Vector3(0, -3.3, 0), Vector3.ZERO, m.metal)
	_box(outside, Vector3(0.08, 2.6, 7.0), n1 + Vector3(0, -5.6, 0), Vector3.ZERO, m.panel, true)

	# Antena parabólica arriba de COMMS.
	var top := n2 + Vector3(0, 1.8 + 3.5 + 0.3, 0)
	_cyl(outside, 0.06, 1.4, top + Vector3(0, 0.7, 0), Vector3.ZERO, m.metal)
	var dish := _sphere(outside, 0.9, top + Vector3(0, 1.45, 0.3), m.panel)
	dish.scale = Vector3(1, 0.3, 1)
	dish.rotation = Vector3(-0.5, 0, 0)
	_cyl(outside, 0.03, 0.9, top + Vector3(0, 1.9, 0.6), Vector3(-0.5, 0, 0), m.dark)
	_blink_light(outside, top + Vector3(0, 2.4, 0.85), Color(1, 1, 1), 0.7)

	# Afuera de la esclusa: luz roja, lámpara que alumbra el casco y barandales para no perderte.
	var lock_end := n1 + Vector3.LEFT * (1.8 + 3.0 + 0.35)
	_blink_light(outside, lock_end + Vector3(0, 1.75, 0), Color(1, 0.15, 0.1), 0.3)
	var flood := OmniLight3D.new()
	flood.position = lock_end + Vector3(-0.8, 2.2, 0)
	flood.light_color = Color(0.85, 0.9, 1.0)
	flood.light_energy = 0.8
	flood.omni_range = 9.0
	flood.light_cull_mask = 2  # solo ilumina lo de afuera
	flood.shadow_enabled = true
	outside.add_child(flood)
	_box(outside, Vector3(0.3, 0.15, 0.2), lock_end + Vector3(-0.5, 1.95, 0), Vector3(0, 0, 0.3), m.lamp)
	for zz in [-0.6, 0.6]:
		_cyl(outside, 0.03, 3.2, n1 + Vector3(-3.4, 1.98, zz), Vector3(0, 0, PI / 2), m.rail)
		_cyl(outside, 0.03, 7.6, n1 + Vector3(zz, 1.98, 5.8), Vector3(PI / 2, 0, 0), m.rail)

	# El nombre de la estación pintado en el laboratorio.
	# Va por debajo, donde no hay ventanas (por los lados se veía a través de ellas).
	var name_label := _sign(outside, "ESTACION ALBA", n1 + Vector3(0, -1.97, 5.8), Vector3.ZERO, 96, Color(0.12, 0.2, 0.45))
	name_label.basis = Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0))  # texto a lo largo del módulo, mirando hacia abajo
	name_label.pixel_size = 0.008
	name_label.shaded = true


func _blink_light(parent: Node, pos: Vector3, color: Color, offset: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.omni_range = 4.0
	l.light_cull_mask = 2
	l.set_meta("blink", offset)
	l.add_to_group("luz_especial")
	parent.add_child(l)
	var bulb_mat := _mat("", color, 1.0, color, 6.0)
	glows.erase(bulb_mat)  # está afuera: no se apaga con la estación
	var bulb := _sphere(l, 0.08, Vector3.ZERO, bulb_mat)
	bulb.layers = 2


# ---------------------------------------------------------------- cosas que flotan

func _floating_bag(pos: Vector3, spin: Vector3) -> RigidBody3D:
	var b := _rigid(pos, spin, 2.0, Vector3(0.5, 0.32, 0.35))
	_box(b, Vector3(0.5, 0.32, 0.35), Vector3.ZERO, Vector3.ZERO, m.fabric)
	_box(b, Vector3(0.52, 0.04, 0.05), Vector3(0, 0.1, 0), Vector3.ZERO, m.dark)
	return b


func _floating_tablet(pos: Vector3) -> void:
	var b := _rigid(pos, Vector3(0.15, 0.3, 0.05), 0.5, Vector3(0.3, 0.03, 0.2))
	_box(b, Vector3(0.3, 0.02, 0.2), Vector3.ZERO, Vector3.ZERO, m.dark)
	_box(b, Vector3(0.26, 0.005, 0.16), Vector3(0, 0.012, 0), Vector3.ZERO, m.screen_blue)


func _floating_food(pos: Vector3) -> void:
	var b := _rigid(pos, Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.5, 0.2, Vector3(0.1, 0.14, 0.03))
	_box(b, Vector3(0.1, 0.14, 0.03), Vector3.ZERO, Vector3.ZERO, [m.food_a, m.food_b][rng.randi() % 2])


## Un patito de hule. Alguien lo trajo de casa.
func _floating_duck(pos: Vector3) -> void:
	var b := _rigid(pos, Vector3(0.1, 0.25, 0.05), 0.2, Vector3(0.2, 0.2, 0.25))
	var duck := _sphere(b, 0.09, Vector3(0, -0.02, 0), m.rail)
	duck.scale = Vector3(1, 0.8, 1.3)
	_sphere(b, 0.055, Vector3(0, 0.08, 0.07), m.rail)
	_box(b, Vector3(0.05, 0.02, 0.05), Vector3(0, 0.07, 0.13), Vector3.ZERO, m.beak)
	_box(b, Vector3(0.015, 0.015, 0.015), Vector3(0.03, 0.1, 0.11), Vector3.ZERO, m.dark)
	_box(b, Vector3(0.015, 0.015, 0.015), Vector3(-0.03, 0.1, 0.11), Vector3.ZERO, m.dark)


func _rigid(pos: Vector3, spin: Vector3, mass: float, size: Vector3) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.gravity_scale = 0.0
	b.position = pos
	b.angular_velocity = spin
	b.mass = mass
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	b.add_child(shape)
	b.freeze = Engine.is_editor_hint()  # quietas en el editor, flotan al jugar
	add_child(b)
	return b


# ---------------------------------------------------------------- ayudantes

func _make_materials() -> void:
	glows.clear()
	m.panel = _mat("panel_blanco", Color.WHITE, 1.0)
	m.panel2 = _mat("panel_crema", Color.WHITE, 1.0)
	m.wall = _mat("pared_acolchada", Color.WHITE, 1.0, Color.BLACK, 0.0, false, Vector2(6, 3))
	m.hull = _mat("casco", Color.WHITE, 1.0, Color.BLACK, 0.0, false, Vector2(12, 4))
	# La cara de afuera del casco "de adentro" no se dibuja: la tapa la copia exterior,
	# que solo ilumina la luz del espacio (así las lámparas de adentro no alumbran el casco por fuera).
	var invisible := Shader.new()
	invisible.code = "shader_type spatial;\nrender_mode unshaded;\nvoid fragment() { discard; }"
	m.hidden = ShaderMaterial.new()
	m.hidden.shader = invisible
	m.vent = _mat("rejilla", Color.WHITE, 0.6)
	m.stripes = _mat("franjas", Color.WHITE, 0.4)
	m.metal = _mat("metal", Color.WHITE, 0.5)
	m.dark = _mat("metal", Color(0.22, 0.23, 0.26), 0.5, Color.BLACK, 0.0, true, Vector2.ONE, 0.6)
	m.rail = _mat("metal", Color(0.95, 0.72, 0.12), 0.5, Color.BLACK, 0.0, true, Vector2.ONE, 0.0)  # pintura amarilla
	m.red = _mat("metal", Color(0.75, 0.1, 0.08), 0.5, Color.BLACK, 0.0, true, Vector2.ONE, 0.0)
	m.blue = _mat("metal", Color(0.12, 0.25, 0.7), 0.5, Color.BLACK, 0.0, true, Vector2.ONE, 0.0)
	m.beak = _mat("", Color(1.0, 0.45, 0.05), 1.0)
	m.fabric = _mat("tela", Color.WHITE, 0.5)
	m.fabric_white = _mat("tela", Color(1.1, 1.1, 1.12), 0.5, Color.BLACK, 0.0, false)
	m.bag_blue = _mat("saco_azul", Color.WHITE, 1.0, Color.BLACK, 0.0, false, Vector2(2, 2))
	m.bag_red = _mat("saco_rojo", Color.WHITE, 1.0, Color.BLACK, 0.0, false, Vector2(2, 2))
	m.leaf = _mat("hoja", Color.WHITE, 0.25)
	m.photo = _mat("foto", Color.WHITE, 0.16)
	m.note = _mat("", Color(1.0, 0.9, 0.4), 1.0)
	m.tape = _mat("", Color(0.75, 0.75, 0.72), 1.0)
	m.food_a = _mat("tela", Color(1.0, 0.45, 0.25), 0.15)
	m.food_b = _mat("tela", Color(0.45, 0.8, 0.4), 0.15)
	m.screen_green = _mat("pantalla_verde", Color.WHITE, 0.4, Color.WHITE, 0.9)
	m.terminal = _mat("", Color(0.02, 0.05, 0.03), 1.0, Color(0.1, 0.5, 0.2), 0.5)
	m.screen_blue = _mat("pantalla_azul", Color.WHITE, 0.4, Color.WHITE, 0.9)
	m.map = _mat("mapa", Color.WHITE, 0.7, Color.WHITE, 1.8)
	m.strip = _mat("", Color(0.9, 0.9, 0.88), 1.0, Color(1.0, 0.95, 0.85), 2.5)
	m.strip_pink = _mat("", Color(0.9, 0.7, 0.85), 1.0, Color(1.0, 0.4, 0.9), 2.5)
	m.lamp = _mat("", Color(1, 1, 1), 1.0, Color(1.0, 0.85, 0.65), 6.0)
	m.ceiling_lamp = _mat("", Color(1, 1, 1), 1.0, Color(1.0, 0.95, 0.88), 5.0)
	m.oven = _mat("rejilla", Color.WHITE, 0.3, Color(1.0, 0.45, 0.15), 1.5)
	m.green_light = _mat("", Color(1, 1, 1), 1.0, Color(0.2, 1.0, 0.3), 5.0)
	m.glass_tube = _mat("", Color(0.7, 0.9, 1.0), 1.0, Color(0.3, 0.5, 0.6), 0.8)
	m.red_light = _mat("", Color(1, 1, 1), 1.0, Color(1.0, 0.1, 0.05), 5.0)
	m.visor = _mat("", Color(0.5, 0.35, 0.1), 1.0, Color.BLACK, 0.0, true, Vector2.ONE, 1.0, 0.05)  # visera dorada
	m.solar = _mat("solar", Color.WHITE, 0.8)
	# Vidrio de verdad: casi transparente, con reflejos. No da sombra: la luz de afuera entra por las ventanas.
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.75, 0.85, 0.9, 0.04)
	glass.roughness = 0.03
	glass.metallic_specular = 0.6
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.glass = glass


## Material con texturas de verdad (color, relieve y rugosidad/metal).
## uv_scale: metros que ocupa la textura (si box_mapping); repeat: repeticiones (si no).
## metal / rough: si no son -1, reemplazan lo que dice la textura.
func _mat(tex: String, color: Color, uv_scale: float, glow := Color.BLACK, glow_energy := 0.0, box_mapping := true, repeat := Vector2.ONE, metal := -1.0, rough := -1.0) -> BaseMaterial3D:
	var mat := ORMMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.5
	if tex != "":
		var albedo: Texture2D = load("res://texturas/%s_color.png" % tex)
		mat.albedo_texture = albedo
		mat.normal_enabled = true
		mat.normal_texture = load("res://texturas/%s_normal.png" % tex)
		mat.orm_texture = load("res://texturas/%s_orm.png" % tex)
		mat.roughness = 1.0
		mat.metallic = 1.0
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if glow_energy > 0.0:
			mat.emission_texture = albedo
	if metal >= 0.0:
		mat.metallic = metal
	if rough >= 0.0:
		mat.roughness = rough
	if box_mapping:
		mat.uv1_triplanar = true
		mat.uv1_triplanar_sharpness = 6.0
		mat.uv1_scale = Vector3.ONE / uv_scale
	else:
		mat.uv1_scale = Vector3(repeat.x, repeat.y, 1.0)
	if glow_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = glow
		mat.emission_energy_multiplier = glow_energy
		glows[mat] = glow_energy
	return mat


## Se va (o regresa) la luz de la estación: se apagan las lámparas, las pantallas y las tiras de luz.
## Solo queda la luz que entra por las ventanas (del planeta, del Sol o del disco del agujero negro).
func set_apagon(on: bool) -> void:
	apagon = on
	for l in get_tree().get_nodes_in_group("luz_interior"):
		if l.light_cull_mask == 1:  # las de afuera (misiones afuera) no son de la estación
			l.visible = not on
	for mat in glows:
		mat.emission_energy_multiplier = 0.0 if on else glows[mat]


func _unhandled_input(event: InputEvent) -> void:
	if not Engine.is_editor_hint() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		set_apagon(not apagon)  # para probar: F5 = se va la luz


func _sign(parent: Node, text: String, pos: Vector3, rot: Vector3, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size * 2
	l.pixel_size = 0.0018
	l.outline_size = 0
	l.modulate = color
	l.shaded = true  # pintado en la pared: en el apagón no se ve
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.position = pos
	l.rotation = rot
	parent.add_child(l)
	return l


func _csg_tube(parent: Node, r: float, z0: float, z1: float, xf: Transform3D, mat: Material) -> void:
	var c := CSGCylinder3D.new()
	c.radius = r
	c.height = z1 - z0
	c.sides = 64
	c.material = mat
	c.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, (z0 + z1) / 2.0))
	parent.add_child(c)
	if parent == shells:
		var copy := c.duplicate() as CSGCylinder3D
		copy.radius = r + 0.03
		copy.height = c.height + 0.06
		ext_shells.add_child(copy)
		ext_inner.add_child(c.duplicate())


func _csg_sphere(parent: Node, r: float, pos: Vector3, mat: Material) -> void:
	var s := CSGSphere3D.new()
	s.radius = r
	s.radial_segments = 64
	s.rings = 32
	s.smooth_faces = true
	s.material = mat
	s.position = pos
	parent.add_child(s)
	if parent == shells:
		var copy := s.duplicate() as CSGSphere3D
		copy.radius = r + 0.03
		ext_shells.add_child(copy)
		ext_inner.add_child(s.duplicate())


func _box(parent: Node, size: Vector3, pos: Vector3, rot: Variant, mat: Variant = null, collide := false) -> MeshInstance3D:
	# Se puede llamar sin rotación: _box(padre, tamaño, posición, material)
	if rot is Material:
		mat = rot
		rot = Vector3.ZERO
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		shape.shape = bs
		body.add_child(shape)
		mi.add_child(body)
	return mi


func _static_cylinder(parent: Node, r: float, h: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = r
	cs.height = h
	shape.shape = cs
	body.add_child(shape)
	parent.add_child(body)


func _cyl(parent: Node, r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = clampi(int(r * 300.0), 12, 48)
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _sphere(parent: Node, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 32
	sm.rings = 16
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _capsule(parent: Node, r: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 24
	cm.rings = 8
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## Un aro (de frente apunta hacia Z del módulo).
func _ring(parent: Node, pos: Vector3, r_in: float, r_out: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r_in
	tm.outer_radius = r_out
	tm.rings = 64
	tm.ring_segments = 12
	mi.mesh = tm
	mi.position = pos
	mi.rotation = Vector3(PI / 2, 0, 0)
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _light(parent: Node, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.0
	l.light_cull_mask = 1  # solo adentro: no alumbra el casco por fuera
	l.shadow_enabled = true
	l.shadow_bias = 0.03
	l.shadow_normal_bias = 1.0
	l.light_size = 0.15  # sombras suaves, como de lámpara de panel
	l.add_to_group("luz_interior")
	parent.add_child(l)
	return l


## Un poquito de polvo en el aire: hace visibles los rayos de luz que entran por las ventanas.
func _haze(parent: Node, pos: Vector3, size: Vector3, shape: int) -> void:
	if not m.has("haze"):
		var fm := FogMaterial.new()
		fm.density = 0.035
		fm.albedo = Color(0.95, 0.95, 0.95)
		fm.edge_fade = 0.3
		m.haze = fm
	var f := FogVolume.new()
	f.shape = shape as RenderingServer.FogVolumeShape
	f.size = size
	f.position = pos
	f.material = m.haze
	parent.add_child(f)


func _basis_y_to(d: Vector3) -> Basis:
	# Un giro que apunta el eje Y hacia "d" (los cilindros de Godot van a lo largo de Y).
	var axis := Vector3.UP.cross(d)
	if axis.length() < 0.001:
		return Basis() if d.y > 0 else Basis(Vector3.RIGHT, PI)
	return Basis(axis.normalized(), Vector3.UP.angle_to(d))
