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
const NODE_R := 2.0  # radio interior de los nodos redondos (esferas)
const NODE_HALF := 2.2  # medio largo de los nodos cilíndricos
const WALL := 0.3    # grueso de la pared entre un módulo y su nodo (ahí va la escotilla)
const RUSOS := ["carga", "habitacion", "cocina"]  # módulos del segmento ruso: redondos, color salmón
const TRUSS := Vector3(0, 3.4, -6.5)  # centro de la viga grande (encima del LAB-1)
const TRUSS_HALF := 34.0  # la viga mide 68 m de punta a punta
const WING_LEN := 19.0    # largo de cada ala solar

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
var nodes := {}              # posición del nodo -> {nombre, eje, esfera}
var vents := []              # rejillas que se deslizan al acercarte: [media rejilla, centro del hueco, posición cerrada, hacia dónde se corre]
var zones := []              # el espacio de adentro, como tubos: [inicio, fin, radio] (para saber si estás afuera)

# Materiales realistas (texturas en texturas/, hechas con herramientas/generar_texturas.py)
var m := {}
const Objetos := preload("res://objetos.gd")
var obj  # trajes, patito, bolsas y demás cosas detalladas (objetos.gd)
var glows := {}             # material que brilla -> su brillo normal (para el apagón)
var apagon := false          # true = se fue la luz: solo alumbra lo de afuera


func _ready() -> void:
	for c in get_children():
		c.free()
	rng.seed = 7  # misma "suerte" siempre: la estación sale igual cada vez
	used_dirs.clear()
	nodes.clear()
	vents.clear()
	zones.clear()
	_make_materials()
	obj = Objetos.new(self)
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

	# Como la estación de verdad (la ISS): un eje largo de módulos unidos por nodos cilíndricos,
	# laboratorios a los lados y atrás el segmento "ruso" (redondo, paredes color salmón).
	# Arriba del laboratorio va la viga larga con las alas solares.
	var n1 := Vector3.ZERO
	_node("NODO 1", n1, Vector3.BACK)
	# Adelante: el laboratorio principal, el Nodo 2 con los otros dos laboratorios y el puente.
	var n2 := _link("LAB-1", n1, Vector3.FORWARD, 8.5, [4.2], "laboratorio", "NODO 2", Vector3.BACK)
	_module("PUENTE", n2, Vector3.FORWARD, 6.0, [2.0, 4.0], "puente")
	_module("LAB-2", n2, Vector3.LEFT, 7.0, [], "laboratorio2")
	_module("LAB-3", n2, Vector3.RIGHT, 11.0, [3.0, 8.0], "laboratorio3")
	_module("COMMS", n2, Vector3.UP, 3.5, [], "comms")
	_module("DORMITORIOS", n2, Vector3.DOWN, 5.0, [], "dormitorio")
	# Al lado: la esclusa, y el gimnasio que lleva al Nodo 3 (cúpula, almacén, taller, invernadero).
	_module("ESCLUSA", n1, Vector3.LEFT, 5.0, [], "esclusa")
	var n3 := _link("GIMNASIO", n1, Vector3.RIGHT, 4.0, [], "gimnasio", "NODO 3", Vector3.RIGHT)
	_cupola(n3, Vector3.DOWN)
	_module("ALMACEN", n3, Vector3.RIGHT, 6.0, [], "almacen")
	_module("TALLER", n3, Vector3.FORWARD, 4.5, [2.5], "taller")
	_module("INVERNADERO", n3, Vector3.BACK, 6.0, [1.5, 3.5], "invernadero")
	# Atrás: el segmento ruso. Carga, un nodo redondo, la cocina arriba y la habitación al final.
	var nr := _link("CARGA", n1, Vector3.BACK, 12.0, [2.0, 6.0, 10.0], "carga", "NODO RUSO", Vector3.BACK, true)
	_module("COCINA", nr, Vector3.UP, 4.0, [2.0], "cocina")
	_module("HAB", nr, Vector3.BACK, 12.0, [1.5, 4.0, 6.5, 9.0], "habitacion")
	_node_details()
	_exterior(n1, n2, n3, nr)
	# Los mismos huecos (ventanas, compuerta) se recortan también del casco de afuera.
	var ext_holes := holes.duplicate()
	ext.add_child(ext_holes)
	for v in outside.find_children("*", "VisualInstance3D", true, false):
		v.layers = 2


# ---------------------------------------------------------------- nodos y módulos

func _node(label_text: String, pos: Vector3, axis: Vector3, sphere := false) -> void:
	used_dirs[pos] = []
	nodes[pos] = {"nombre": label_text, "eje": axis, "esfera": sphere}
	var hub := Node3D.new()
	hub.name = label_text.replace(" ", "")
	details.add_child(hub)
	if sphere:
		# Nodo redondo (como el compartimento de paso del módulo ruso).
		hub.position = pos
		zones.append([pos, pos, NODE_R])
		_csg_sphere(shells, NODE_R + 0.4, pos, m.hidden)
		_csg_sphere(interior, NODE_R, pos, m.wall_ruso)
		_haze(hub, Vector3.ZERO, Vector3.ONE * NODE_R * 2.0, RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID)
		_light(hub, Vector3(0, 0.9, 0), Color(1.0, 0.93, 0.85), 1.2, 5.0)
		return
	# Nodo cilíndrico (como los de la ISS): un cuarto con cuatro escotillas a los lados y dos en las puntas.
	var up := Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT
	hub.transform = Transform3D(Basis.looking_at(-axis, up), pos)
	var xf := hub.transform
	zones.append([pos - axis * NODE_HALF, pos + axis * NODE_HALF, R_IN])
	_csg_tube(shells, R_OUT, -NODE_HALF - WALL, NODE_HALF + WALL, xf, m.hidden)
	_csg_tube(interior, R_IN, -NODE_HALF, NODE_HALF, xf, m.wall)
	_haze(hub, Vector3.ZERO, Vector3(2.6, 2.6, NODE_HALF * 2.0), RenderingServer.FOG_VOLUME_SHAPE_BOX)
	for z in [-1.3, 1.3]:
		_light(hub, Vector3(0, 0.95, z), Color(1.0, 0.97, 0.93), 1.4, 5.0)
		_box(hub, Vector3(0.5, 0.025, 0.3), Vector3(0, RACK - 0.005, z), Vector3.ZERO, m.ceiling_lamp)


## Pone un módulo que sale de "from" y al final un nodo nuevo. Regresa dónde quedó el nodo.
func _link(label_text: String, from: Vector3, dir: Vector3, length: float, windows: Array, kind: String, node_label: String, axis: Vector3, sphere := false) -> Vector3:
	var end := _module(label_text, from, dir, length, windows, kind, node_label)
	var p := end + dir * _extent({"eje": axis, "esfera": sphere}, dir)
	_node(node_label, p, axis, sphere)
	used_dirs[p].append(-dir)
	return p


## Qué tan lejos del centro del nodo está su pared interior, en esa dirección.
func _extent(info: Dictionary, dir: Vector3) -> float:
	if info.esfera:
		return NODE_R
	return NODE_HALF if absf(dir.dot(info.eje)) > 0.9 else R_IN


## Lo de adentro de los nodos (racks, barandales, escotillas cerradas). Va al final,
## cuando ya se sabe qué salidas tienen módulo.
func _node_details() -> void:
	for pos in nodes:
		var info: Dictionary = nodes[pos]
		var hub := details.get_node(info.nombre.replace(" ", "")) as Node3D
		for d in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			if d in used_dirs[pos]:
				continue
			_closed_hatch(pos + d * (_extent(info, d) - 0.02), d, info.esfera)
		if info.esfera:
			# Tubos azules alrededor, como en los módulos rusos.
			obj.ring(hub, Vector3(0, 0, 0), 1.88, 0.03, m.pipe, Vector3(PI / 2, 0, 0))
			obj.ring(hub, Vector3(0, 0, 0), 1.88, 0.03, m.pipe, Vector3(0, 0, PI / 2))
			continue
		var axis: Vector3 = info.eje
		var inv := hub.transform.basis.inverse()
		var code: String = info.nombre.right(1)
		var index := 0
		for z in [-1.65, 0.0, 1.65]:
			for side in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT]:
				var world_side: Vector3 = (hub.transform.basis * side).round()
				if z == 0.0 and world_side in used_dirs[pos]:
					# Escotilla abierta: marco cuadrado alrededor del hueco hacia el módulo.
					var frame := Node3D.new()
					frame.position = side * (RACK + 0.02)
					frame.basis = Basis(Vector3.BACK, Vector3.UP.signed_angle_to(side, Vector3.BACK))
					hub.add_child(frame)
					for k in 4:
						var a := k * PI / 2
						_box(frame, Vector3(0.12, 0.3, 1.6), Vector3(cos(a) * 0.74, 0.12, sin(a) * 0.74), Vector3(0, a, 0), m.metal, true)
					continue
				index += 1
				_rack(hub, side, z, "nodo", "N%s-%d" % [code, index])
		_corners(hub, -NODE_HALF + 0.1, NODE_HALF - 0.1, "nodo")
		_rails(hub, -NODE_HALF + 0.1, NODE_HALF - 0.1)
		_clutter(hub, -NODE_HALF + 0.3, NODE_HALF - 0.3, false)


## Escotilla cerrada en la pared, con su ventanita y su manija.
func _closed_hatch(pos: Vector3, d: Vector3, round_hatch: bool) -> void:
	var hatch := Node3D.new()
	hatch.position = pos
	hatch.basis = _basis_y_to(-d)
	details.add_child(hatch)
	if round_hatch:
		_cyl(hatch, 0.7, 0.1, Vector3.ZERO, Vector3.ZERO, m.metal)
		_cyl(hatch, 0.55, 0.12, Vector3(0, 0.01, 0), Vector3.ZERO, m.panel_ruso_flat)
	else:
		_box(hatch, Vector3(1.5, 0.08, 1.5), Vector3.ZERO, Vector3.ZERO, m.metal, true)
		_box(hatch, Vector3(1.25, 0.1, 1.25), Vector3(0, 0.02, 0), Vector3.ZERO, m.panel)
	_cyl(hatch, 0.09, 0.04, Vector3(0, 0.07, 0.3), Vector3.ZERO, m.dark)
	_cyl(hatch, 0.07, 0.045, Vector3(0, 0.07, 0.3), Vector3.ZERO, m.glass)
	obj.manija(hatch, Vector3(0, 0.07, -0.25), 0.3, Vector3.ZERO)
	_bolts(hatch, 0.82 if not round_hatch else 0.63, 20, Vector3(0, 0.05, 0), Vector3.ZERO)
	_sign(hatch, "NO ABRIR", Vector3(0, 0.08, 0.5), Vector3(-PI / 2, 0, 0), 20, Color(0.7, 0.1, 0.05))


## Un aro de tornillos (como el mecanismo que une los módulos de la estación real).
func _bolts(parent: Node3D, r: float, count: int, pos: Vector3, rot: Vector3) -> void:
	if not m.has("bolt_mesh"):
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.022
		cm.height = 0.03
		cm.radial_segments = 6
		cm.rings = 1
		m.bolt_mesh = cm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m.bolt_mesh
	mm.instance_count = count
	for i in count:
		var a := TAU * i / count
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * r, 0, sin(a) * r)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m.metal
	mmi.position = pos
	mmi.rotation = rot
	parent.add_child(mmi)


## Un módulo es un tubo que sale de un nodo hacia "dir". Regresa el punto donde termina su pared del fondo.
func _module(label_text: String, from: Vector3, dir: Vector3, length: float, windows: Array, kind: String, to_node := "") -> Vector3:
	var start := _extent(nodes[from], dir) + WALL
	used_dirs[from].append(dir)
	var ruso := kind in RUSOS
	zones.append([from + dir * start, from + dir * (start + length), R_IN])
	var root := Node3D.new()
	root.name = label_text
	root.set_meta("largo", length)  # las misiones lo usan para repartir cosas a lo largo del módulo
	details.add_child(root)
	# El módulo se construye a lo largo de +Z y luego se gira hacia "dir".
	var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	root.transform = Transform3D(Basis.looking_at(-dir, up), from + dir * start)
	var xf := root.transform

	_haze(root, Vector3(0, 0, length / 2.0), Vector3(2.6, 2.6, length), RenderingServer.FOG_VOLUME_SHAPE_BOX)
	var capped := to_node == ""
	_csg_tube(shells, R_OUT, -WALL - 0.1, length + WALL + (0.0 if capped else 0.1), xf, m.hidden)
	_csg_tube(interior, R_IN, 0.0, length, xf, m.wall_ruso if ruso else m.wall)
	# Escotillas: un hueco en la pared gruesa entre el módulo y el nodo.
	_hatchway(root, xf, 0.0, -1.0, ruso)
	if not capped:
		_hatchway(root, xf, length, 1.0, ruso)
	# Letrero en la entrada, para saber a dónde vas.
	_sign(root, label_text, Vector3(0, 0.95, 0.03), Vector3(0, PI, 0), 30, Color(0.15, 0.18, 0.25))
	if to_node:
		_sign(root, to_node, Vector3(0, 0.95, length - 0.03), Vector3.ZERO, 30, Color(0.15, 0.18, 0.25))

	# Ventanas redondas a los lados, centradas en un panel.
	var window_z: Array[float] = []
	for w in windows:
		var wz := 0.625 + roundf(w - 0.625)
		window_z.append(wz)
		for side in [-1.0, 1.0]:
			_porthole(root, xf, Vector3(side, 0, 0), wz, 0.26 if ruso else 0.33)

	# Racks por dentro: arriba, abajo y a los lados (menos donde hay ventana).
	var z := 0.7 if kind == "dormitorio" else 0.15  # en los dormitorios, después de la rendija
	var end_z := length - 0.15
	var index := 0
	while z + 0.95 <= end_z:
		var center := z + 0.475
		var near_window := false
		for wz in window_z:
			if absf(wz - center) < 0.3:
				near_window = true
		var code := "%s%d" % [label_text.left(1), index * 4 + 1]
		_rack(root, Vector3.UP, center, kind, code)
		_rack(root, Vector3.DOWN, center, kind, "%s%d" % [label_text.left(1), index * 4 + 2])
		if near_window:
			_window_frame_panels(root, center, ruso)
		else:
			_rack(root, Vector3.LEFT, center, kind, "%s%d" % [label_text.left(1), index * 4 + 3])
			_rack(root, Vector3.RIGHT, center, kind, "%s%d" % [label_text.left(1), index * 4 + 4])
		z += 1.0
		index += 1
	var run_end := z - 0.05
	if run_end > 1.0:
		_corners(root, 0.15, run_end, kind)
		_rails(root, 0.7 if kind == "dormitorio" else 0.15, run_end)
		if kind != "invernadero":
			_clutter(root, 0.4, run_end - 0.2, ruso)

	# Luces del techo.
	var light_color := Color(1.0, 0.97, 0.93)  # luz LED, casi blanca
	match kind:
		"invernadero": light_color = Color(1.0, 0.45, 0.9)
		"puente": light_color = Color(0.6, 1.0, 0.7)
		"dormitorio": light_color = Color(1.0, 0.75, 0.5)
		"comms": light_color = Color(0.6, 0.8, 1.0)
		"almacen": light_color = Color(0.95, 0.85, 0.6)
		"carga", "habitacion", "cocina": light_color = Color(1.0, 0.9, 0.78)  # focos viejos, más amarillos
	var lz := 1.2
	var count := 0
	while lz < length - 0.3:
		var l := _light(root, Vector3(0, 0.95, lz), light_color, 1.6, 5.0)
		_box(root, Vector3(0.5, 0.025, 0.3), Vector3(0, RACK - 0.005, lz), Vector3.ZERO, m.ceiling_lamp)
		if (kind == "almacen" and count == 1) or (kind == "carga" and count == 3):
			l.set_meta("flicker", true)
			l.add_to_group("luz_especial")
		lz += 2.8
		count += 1

	match kind:
		"laboratorio": _lab_extras(root, length)
		"laboratorio2", "laboratorio3": _lab2_extras(root, length)
		"habitacion":
			_end_window(root, xf, length, 0.35)
			_house_extras(root, length)
		"puente":
			_end_window(root, xf, length, 0.9)
			_bridge_extras(root, length)
		"taller": _workshop_extras(root, length)
		"dormitorio":
			_end_window(root, xf, length, 0.4)
			_dorm_extras(root, xf, length)
		"esclusa": _airlock(root, length)
		"cocina": _kitchen_extras(root, length)
		"almacen": _storage_extras(root, length)
		"carga": _cargo_extras(root, length)
		"invernadero":
			_end_window(root, xf, length, 0.6)
			_greenhouse_extras(root, length)
		"gimnasio": _gym_extras(root, length)
		"comms": _comms_extras(root, length)
	return from + dir * (start + length + WALL)


## La escotilla de una punta del módulo: hueco en la pared, tapa con aro de tornillos,
## marco y (en los módulos "americanos") parches de misión y banderas alrededor.
## s = -1: la punta del principio (el hueco va hacia atrás); s = 1: la del final.
func _hatchway(root: Node3D, xf: Transform3D, z: float, s: float, ruso: bool) -> void:
	var neck: CSGShape3D
	if ruso:
		var c := CSGCylinder3D.new()
		c.radius = 0.62
		c.height = 1.4
		c.sides = 40
		neck = c
		neck.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, z + s * 0.6))
	else:
		var b := CSGBox3D.new()
		b.size = Vector3(1.36, 1.36, 1.4)
		neck = b
		neck.transform = xf * Transform3D(Basis(), Vector3(0, 0, z + s * 0.6))
	neck.material = m.metal
	interior.add_child(neck)
	var face := Node3D.new()
	face.position = Vector3(0, 0, z - s * 0.012)
	face.rotation = Vector3(-PI / 2 * s, 0, 0)  # el eje Y de "face" apunta hacia adentro del módulo
	root.add_child(face)
	var plate := MeshInstance3D.new()
	plate.mesh = _plate_mesh(ruso)
	plate.material_override = m.panel_ruso_flat if ruso else m.bulkhead
	face.add_child(plate)
	if ruso:
		obj.ring(face, Vector3(0, 0.02, 0), 0.66, 0.05, m.metal)
		_bolts(face, 0.82, 18, Vector3(0, 0.01, 0), Vector3.ZERO)
	else:
		for k in 4:
			var a := k * PI / 2
			_box(face, Vector3(0.1, 0.1, 1.56), Vector3(cos(a) * 0.73, 0.04, sin(a) * 0.73), Vector3(0, a, 0), m.metal)
		_bolts(face, 1.08, 28, Vector3(0, 0.01, 0), Vector3.ZERO)
		if s < 0.0:
			# Parches de misión, banderas y avisos pegados alrededor de la escotilla.
			var spots := [Vector3(0, 0.02, -0.97), Vector3(0.97, 0.02, 0), Vector3(-0.97, 0.02, 0), Vector3(0, 0.02, 0.97)]
			for i in spots.size():
				if rng.randf() < 0.75:
					_decal(face, spots[i], rng.randi_range(0, 15), 0.26 if i % 2 else 0.3)


## Tapa plana (un disco) con el hueco de la escotilla en medio: cuadrado o redondo.
func _plate_mesh(ruso: bool) -> Mesh:
	var key := "plate_ruso" if ruso else "plate"
	if m.has(key):
		return m[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 64
	var outer := R_IN + 0.02
	for i in n:
		var pts := []
		for k in 2:
			var a := TAU * (i + k) / n
			var dir := Vector2(cos(a), sin(a))
			var inner := 0.66 if ruso else 0.69 / maxf(absf(dir.x), absf(dir.y))
			pts.append([dir * inner, dir * outer])
		var quad := [pts[0][0], pts[0][1], pts[1][1], pts[1][0]]
		for t in [[0, 2, 1], [0, 3, 2]]:
			for idx in t:
				var p: Vector2 = quad[idx]
				st.set_normal(Vector3.UP)
				st.set_uv(p * 0.5)
				st.add_vertex(Vector3(p.x, 0, p.y))
	st.generate_tangents()
	m[key] = st.commit()
	return m[key]


## Una calcomanía (parche, bandera o aviso) del atlas texturas/parches.png. Mira hacia +Y.
func _decal(parent: Node3D, pos: Vector3, cell: int, size: float) -> MeshInstance3D:
	var key := "decal_%d" % cell
	if not m.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://texturas/parches.png")
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.roughness = 0.7
		mat.uv1_scale = Vector3(0.25, 0.25, 1)
		mat.uv1_offset = Vector3((cell % 4) * 0.25, (cell / 4) * 0.25, 0)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m[key] = mat
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m[key]
	mi.position = pos
	mi.rotation = Vector3(-PI / 2, rng.randf_range(-0.15, 0.15), 0)
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- zonas especiales

## La cúpula, como la de la estación real: un domo de seis lados con seis ventanas
## trapezoidales y una redonda arriba, con sus tapas abiertas por fuera.
func _cupola(from: Vector3, dir: Vector3) -> void:
	var start := _extent(nodes[from], dir) + WALL
	used_dirs[from].append(dir)
	var root := Node3D.new()
	root.name = "CUPULA"
	root.set_meta("largo", 1.4)
	details.add_child(root)
	var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	root.transform = Transform3D(Basis.looking_at(-dir, up), from + dir * start)
	var xf := root.transform
	zones.append([from + dir * start, from + dir * (start + 1.2), 1.3])
	var out := Node3D.new()  # lo de afuera de la cúpula (capa 2: solo la ilumina el espacio)
	out.transform = xf
	outside.add_child(out)
	_hatchway(root, xf, 0.0, -1.0, true)
	# Cuello corto y luego el domo de seis lados.
	_csg_tube(shells, 1.45, -WALL - 0.1, 0.35, xf, m.hidden)
	_csg_tube(interior, 1.15, 0.0, 0.36, xf, m.metal)
	var z0 := 0.3
	var z1 := 1.35
	var rb := 1.55   # radio de abajo (esquinas)
	var rt := 0.85   # radio de arriba
	var shell := CSGMesh3D.new()
	shell.mesh = _prism(_hexagon(rb + 0.12, z0 - 0.1), _hexagon(rt + 0.1, z1 + 0.12))
	shell.material = m.hidden
	shell.transform = xf
	shells.add_child(shell)
	var ext_copy := shell.duplicate() as CSGMesh3D
	ext_copy.mesh = _prism(_hexagon(rb + 0.15, z0 - 0.13), _hexagon(rt + 0.13, z1 + 0.15))
	ext_shells.add_child(ext_copy)
	ext_inner.add_child(shell.duplicate())
	var hollow := CSGMesh3D.new()
	hollow.mesh = _prism(_hexagon(rb, z0), _hexagon(rt, z1))
	hollow.material = m.panel  # por dentro es blanca, como la de verdad
	hollow.transform = xf
	interior.add_child(hollow)
	# Ventanas.
	var glass_faces := PackedVector3Array()
	var bottom := _hexagon(rb, z0)
	var top := _hexagon(rt, z1)
	for i in 6:
		var b0: Vector3 = bottom[i]
		var b1: Vector3 = bottom[(i + 1) % 6]
		var t0: Vector3 = top[i]
		var t1: Vector3 = top[(i + 1) % 6]
		var n := (b0 + b1 - t0 - t1).cross(b1 - b0).normalized()
		if n.dot(b0 + b1) < 0.0:
			n = -n
		var c := [_bilerp(b0, b1, t0, t1, 0.14, 0.12), _bilerp(b0, b1, t0, t1, 0.86, 0.12), _bilerp(b0, b1, t0, t1, 0.8, 0.86), _bilerp(b0, b1, t0, t1, 0.2, 0.86)]
		var inner := PackedVector3Array()
		var outer := PackedVector3Array()
		for p in c:
			inner.append(p - n * 0.5)
			outer.append(p + n * 0.6)
		var hole := CSGMesh3D.new()
		hole.mesh = _prism(inner, outer)
		hole.material = m.metal
		hole.transform = xf
		holes.add_child(hole)
		for k in [[0, 1, 2], [0, 2, 3]]:
			for idx in k:
				glass_faces.append(c[idx] + n * 0.04)
		# Tapa abierta por fuera (la cierran para que no le peguen piedritas).
		var hinge0: Vector3 = c[0] + n * 0.16
		var hinge1: Vector3 = c[1] + n * 0.16
		var radial := Vector3((b0 + b1).x, (b0 + b1).y, 0).normalized()
		var lip := radial * 0.75 - Vector3(0, 0, 0.35)
		var sh := PackedVector3Array([hinge0, hinge1, hinge1 + lip, hinge0 + lip])
		var sh2 := PackedVector3Array()
		for p in sh:
			sh2.append(p + n * 0.025)
		var shutter := MeshInstance3D.new()
		shutter.mesh = _prism(sh, sh2, false)
		shutter.material_override = m.hull
		out.add_child(shutter)
	# Ventana redonda de arriba.
	var top_hole := CSGCylinder3D.new()
	top_hole.radius = 0.4
	top_hole.height = 0.8
	top_hole.sides = 48
	top_hole.material = m.metal
	top_hole.transform = xf * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, z1 + 0.1))
	holes.add_child(top_hole)
	var top_glass := _cyl(root, 0.42, 0.02, Vector3(0, 0, z1 + 0.06), Vector3(PI / 2, 0, 0), m.glass)
	_static_cylinder(top_glass, 0.42, 0.05)
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in glass_faces:
		gst.add_vertex(p)
	gst.generate_normals()
	var glass := MeshInstance3D.new()
	glass.mesh = gst.commit()
	glass.material_override = m.glass
	root.add_child(glass)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cs := ConcavePolygonShape3D.new()
	cs.set_faces(glass_faces)
	cs.backface_collision = true
	shape.shape = cs
	body.add_child(shape)
	glass.add_child(body)
	# Barandal dorado por fuera, arriba.
	obj.ring(out, Vector3(0, 0, z1 + 0.1), rt + 0.25, 0.02, obj.m.gold, Vector3(PI / 2, 0, 0))
	# Por dentro: la consola del brazo robótico y un letrero.
	_box(root, Vector3(1.0, 0.3, 0.12), Vector3(0, -0.95, 0.25), Vector3(-0.3, 0, 0), m.panel, true)
	for i in 2:
		_box(root, Vector3(0.3, 0.18, 0.02), Vector3(-0.22 + i * 0.44, -0.93, 0.32), Vector3(-0.3, 0, 0), m.dark)  # pantallas apagadas (no deslumbran)
	_sign(root, "NO TE DUERMAS AQUI", Vector3(0, 1.0, 0.25), Vector3(0, PI, 0), 18, Color(0.2, 0.2, 0.25))
	_light(root, Vector3(0, -0.8, 0.5), Color(0.5, 0.7, 1.0), 0.3, 2.5)
	# Sin polvo en el aire aquí: con tanta ventana, la luz de afuera se veía como manchas.


func _hexagon(r: float, z: float) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in 6:
		var a := TAU * i / 6.0
		p.append(Vector3(cos(a) * r, sin(a) * r, z))
	return p


func _bilerp(b0: Vector3, b1: Vector3, t0: Vector3, t1: Vector3, u: float, v: float) -> Vector3:
	return b0.lerp(b1, u).lerp(t0.lerp(t1, u), v)


## Un sólido cerrado entre dos polígonos (mismo número de puntos): sirve para el domo,
## los huecos de las ventanas y las tapas. Las caras se voltean solas hacia afuera.
func _prism(a: PackedVector3Array, b: PackedVector3Array, for_csg := true) -> ArrayMesh:
	var center := Vector3.ZERO
	for p in a + b:
		center += p
	center /= a.size() * 2
	var tris := []
	var n := a.size()
	for i in n:
		var j := (i + 1) % n
		tris.append([a[i], a[j], b[j]])
		tris.append([a[i], b[j], b[i]])
	for i in range(1, n - 1):
		tris.append([a[0], a[i], a[i + 1]])
		tris.append([b[0], b[i], b[i + 1]])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		var nrm: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
		var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
		# Godot dibuja de frente los triángulos en sentido del reloj: si la normal apunta hacia adentro, se voltea.
		var order := [0, 2, 1] if nrm.dot(mid - center) > 0.0 else [0, 1, 2]
		for k in order:
			st.set_uv(Vector2(t[k].x + t[k].z, t[k].y + t[k].z) * 0.5)
			st.add_vertex(t[k])
	if for_csg:
		st.index()  # el CSG necesita una malla cerrada de verdad: vértices compartidos entre caras
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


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
	# Trajes espaciales colgados a los lados, de frente al pasillo.
	for side in [-1.0, 1.0]:
		var suit := Node3D.new()
		suit.position = Vector3(side * 0.72, 0, 1.3)
		suit.rotation = Vector3(0, -side * PI / 2, 0)
		suit.scale = Vector3.ONE * 0.78
		root.add_child(suit)
		obj.traje(suit, side > 0, "IBARRA" if side > 0 else "KOVAC")


func _lab_extras(root: Node3D, length: float) -> void:
	# Cables que corren por una esquina.
	obj.cables(root, Vector3(0.9, 0.95, 0.6), Vector3(0.9, 0.95, length - 0.5), 5, 0.05)
	# Laptop en su brazo, junto a la caja de guantes.
	var lap := Node3D.new()
	lap.position = Vector3(0.75, -0.55, 3.6)
	lap.rotation = Vector3(0, -PI / 2, 0)
	root.add_child(lap)
	obj.laptop(lap)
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
	# La mesa donde comen (con correas para que no se vuele la comida).
	_box(root, Vector3(0.8, 0.06, 1.1), Vector3(0, -0.65, 7.2), Vector3.ZERO, m.panel_gris, true)
	_box(root, Vector3(0.1, 0.5, 0.1), Vector3(0, -0.95, 7.2), Vector3.ZERO, m.metal)
	for i in 3:
		_box(root, Vector3(0.82, 0.012, 0.03), Vector3(0, -0.615, 6.8 + i * 0.4), Vector3.ZERO, m.bungee)
	var cup := Node3D.new()
	cup.position = Vector3(0.2, -0.55, 7.0)
	root.add_child(cup)
	obj.comida(cup, m.food_a)
	# Al fondo, dos cabinas chiquitas (una por persona), con su puerta y su nombre.
	for side in [-1.0, 1.0]:
		var cab := Node3D.new()
		cab.position = Vector3(side * 0.98, 0, length - 1.4)
		root.add_child(cab)
		_box(cab, Vector3(0.45, 2.3, 1.2), Vector3.ZERO, Vector3.ZERO, m.panel_ruso, true)
		_box(cab, Vector3(0.02, 1.7, 0.75), Vector3(-side * 0.23, -0.1, 0), Vector3.ZERO, m.panel_gris)
		_box(cab, Vector3(0.025, 0.2, 0.3), Vector3(-side * 0.235, 0.45, 0), Vector3.ZERO, m.glass)
		_sign(cab, "OKAFOR" if side > 0 else "VOLKOVA", Vector3(-side * 0.245, 0.85, 0), Vector3(0, -side * PI / 2, 0), 18, Color(0.15, 0.15, 0.2))


func _kitchen_extras(root: Node3D, length: float) -> void:
	# Mesa en medio con correas, bolsitas de comida pegadas con velcro y un horno.
	_box(root, Vector3(0.7, 0.06, 0.9), Vector3(0, -0.6, 2.0), Vector3.ZERO, m.metal, true)
	_box(root, Vector3(0.08, 0.55, 0.08), Vector3(0, -0.9, 2.0), Vector3.ZERO, m.metal)
	for i in 8:
		var food := Node3D.new()
		food.position = Vector3(1.17, 0.35 - (i / 4) * 0.25, 0.9 + (i % 4) * 0.15)
		food.rotation = Vector3(rng.randf_range(-0.1, 0.1), PI / 2, 0)
		root.add_child(food)
		obj.comida(food, [m.food_a, m.food_b][i % 2])
	_box(root, Vector3(0.5, 0.3, 0.02), Vector3(-1.18, 0.3, 3.2), Vector3(0, PI / 2, 0), m.oven)
	_sign(root, "COCINA\nLIMPIA LO QUE FLOTE", Vector3(0, RACK - 0.02, 1.4), Vector3(PI / 2, 0, PI), 20, Color(0.2, 0.15, 0.1))
	for i in 3:
		_floating_food(root.transform * Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.4), 1.5 + i * 0.6))


func _storage_extras(root: Node3D, length: float) -> void:
	# Bolsas de carga apiladas y una red que las detiene.
	for i in 10:
		var z := 0.9 + i * 0.4
		var bag := _box(root, Vector3(0.45, 0.35, 0.38), Vector3(0.7 * (1 if i % 2 else -1), -0.75, z), Vector3(0, rng.randf_range(-0.3, 0.3), 0), null, true)
		bag.mesh = null
		obj.bolsa(bag, Vector3(0.45, 0.35, 0.38), "CTB %02d\n%s" % [i + 1, ["ROPA", "FILTROS", "COMIDA", "HERRAM."][i % 4]])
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


func _lab2_extras(root: Node3D, length: float) -> void:
	# Laboratorio de experimentos: un congelador de muestras, una caja de guantes y banderas.
	var fr := Node3D.new()
	fr.position = Vector3(0.85, 0.1, length * 0.4)
	fr.rotation = Vector3(0, -PI / 2, 0)
	root.add_child(fr)
	_box(fr, Vector3(0.8, 0.6, 0.5), Vector3.ZERO, Vector3.ZERO, m.panel, true)
	_box(fr, Vector3(0.7, 0.5, 0.02), Vector3(0, 0, 0.26), Vector3.ZERO, m.panel_gris)
	obj.manija(fr, Vector3(0.25, 0, 0.27), 0.2, Vector3(PI / 2, 0, PI / 2))
	_sign(fr, "CONGELADOR -80 C\nMUESTRAS BIO", Vector3(-0.1, 0.18, 0.28), Vector3.ZERO, 14, Color(0.1, 0.15, 0.4))
	_box(fr, Vector3(0.05, 0.03, 0.01), Vector3(-0.3, -0.18, 0.28), Vector3.ZERO, m.green_led)
	_floating_bag(root.transform * Vector3(-0.2, 0.2, length * 0.7), Vector3(0.1, -0.2, 0.15))
	_floating_tablet(root.transform * Vector3(0.3, -0.2, length * 0.25))


func _cargo_extras(root: Node3D, length: float) -> void:
	# Módulo de carga (ruso): bolsas por todos lados, amarradas con ligas, y una red.
	for i in 8:
		var z := 1.0 + i * (length - 2.0) / 8.0
		var sz := Vector3(rng.randf_range(0.35, 0.5), rng.randf_range(0.25, 0.35), rng.randf_range(0.3, 0.45))
		var bag := _box(root, sz, Vector3(0.65 * (1 if i % 2 else -1), -0.88, z), Vector3(0, rng.randf_range(-0.3, 0.3), 0), null, true)
		bag.mesh = null
		obj.bolsa(bag, sz, "%d-%02d\nCARGA" % [rng.randi_range(100, 900), i + 1])
	for i in 4:
		_box(root, Vector3(0.02, 0.02, length - 2.0), Vector3(-0.5 + i * 0.33, -0.55, length / 2.0), Vector3.ZERO, m.bungee)
	_sign(root, "NO DEJES NADA SUELTO", Vector3(1.17, 0.3, 3.0), Vector3(0, -PI / 2, 0), 16, Color(0.6, 0.1, 0.1))
	_floating_bag(root.transform * Vector3(0.2, 0.3, length * 0.6), Vector3(0.05, 0.2, 0.1))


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

## Un rack (como los de la estación real) en una de las cuatro paredes.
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
			_box(holder, Vector3(0.22, 0.02, 0.14), Vector3(rng.randf_range(-0.35, 0.35), y - rng.randf_range(0.05, 0.2), rng.randf_range(-0.35, 0.35)), Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)), m.leaf)
		if rng.randf() < 0.4:
			_sphere(holder, 0.04, Vector3(rng.randf_range(-0.3, 0.3), y - 0.15, rng.randf_range(-0.3, 0.3)), m.red)
		return
	if kind == "dormitorio" and (side == Vector3.LEFT or side == Vector3.RIGHT):
		_bunk(holder, face, code)
		return
	if kind in RUSOS:
		_rack_ruso(holder, side, y, kind)
		return
	# Frente de rack con textura (cajones, experimento, bolsas o aviónica).
	var roll := rng.randf()
	if kind == "almacen":
		roll = 0.55
	elif kind == "esclusa":
		roll = 0.7 + roll * 0.3
	var cell := 0 if roll < 0.35 else (1 if roll < 0.5 else (2 if roll < 0.75 else 3))
	_box(holder, Vector3(1.0, depth, 0.95), Vector3(0, face + depth / 2.0, 0), Vector3.ZERO, m.panel, true)
	var front := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.98, 0.93)
	front.mesh = q
	front.material_override = m.racks[cell]
	front.position = Vector3(0, face - 0.003, 0)
	front.rotation = Vector3(PI / 2, 0, 0)
	holder.add_child(front)
	if cell == 2 and rng.randf() < 0.6:
		# Bolsas de verdad amarradas encima (sobresalen del rack).
		for i in rng.randi_range(1, 2):
			var sz := Vector3(rng.randf_range(0.3, 0.42), rng.randf_range(0.18, 0.26), rng.randf_range(0.28, 0.4))
			var bag := _box(holder, sz, Vector3(-0.22 + i * 0.44, y - sz.z / 2.0 - 0.01, rng.randf_range(-0.15, 0.15)), Vector3(PI / 2, rng.randf_range(-0.2, 0.2), 0), null, true)
			bag.mesh = null  # solo sirve para chocar: lo que se ve es la bolsa
			obj.bolsa(bag, sz, "CTB %02d" % rng.randi_range(1, 60))
		_box(holder, Vector3(0.9, 0.01, 0.03), Vector3(0, y - 0.25, 0), Vector3.ZERO, m.strap_blue)
	# Cosas de la tripulación: barandal azul, velcro con cosas pegadas, notas.
	var extra := rng.randf()
	if extra < 0.3:
		_handrail(holder, Vector3(rng.randf_range(-0.3, 0.3), y, rng.randf_range(-0.35, 0.35)), rng.randf() < 0.5)
	elif extra < 0.5:
		_box(holder, Vector3(0.12, 0.004, 0.2), Vector3(rng.randf_range(-0.35, 0.35), y - 0.004, rng.randf_range(-0.3, 0.3)), Vector3.ZERO, m.velcro)
		_cyl(holder, 0.006, 0.14, Vector3(rng.randf_range(-0.3, 0.3), y - 0.012, rng.randf_range(-0.3, 0.3)), Vector3(PI / 2, 0, rng.randf() * PI), [m.blue, m.red, m.dark][rng.randi() % 3])
	elif extra < 0.6:
		_decal(holder, Vector3(rng.randf_range(-0.3, 0.3), y - 0.006, rng.randf_range(-0.3, 0.3)), 12 + rng.randi() % 4, 0.14).rotation.x = PI / 2


## Panel de los módulos rusos: color salmón (piso verde gris), con cosas atornilladas.
func _rack_ruso(holder: Node3D, side: Vector3, y: float, kind: String) -> void:
	var floor := side == Vector3.DOWN
	_box(holder, Vector3(1.0, 0.3, 0.95), Vector3(0, RACK + 0.15, 0), Vector3.ZERO, m.piso_ruso if floor else m.panel_ruso, true)
	var roll := rng.randf()
	if floor:
		if roll < 0.5:
			_handrail(holder, Vector3(rng.randf_range(-0.3, 0.3), y, 0), false)  # para meter los pies
		return
	if roll < 0.2:  # tablero con relojes
		_box(holder, Vector3(0.5, 0.04, 0.35), Vector3(0, y - 0.02, 0), Vector3.ZERO, m.panel_gris)
		for i in 3:
			_cyl(holder, 0.055, 0.03, Vector3(-0.15 + i * 0.15, y - 0.05, 0.05), Vector3.ZERO, m.dark)
			_cyl(holder, 0.045, 0.032, Vector3(-0.15 + i * 0.15, y - 0.051, 0.05), Vector3.ZERO, m.fabric_white)
		for i in 4:
			_box(holder, Vector3(0.03, 0.03, 0.05), Vector3(-0.18 + i * 0.12, y - 0.05, -0.1), Vector3.ZERO, [m.red, m.dark, m.green_led, m.dark][i])
	elif roll < 0.35:  # ventilador redondo
		_cyl(holder, 0.17, 0.08, Vector3(0, y - 0.04, 0), Vector3.ZERO, m.panel_gris)
		_cyl(holder, 0.14, 0.082, Vector3(0, y - 0.04, 0), Vector3.ZERO, m.vent)
	elif roll < 0.6:  # bolsas amarradas con ligas
		var sz := Vector3(rng.randf_range(0.3, 0.5), rng.randf_range(0.18, 0.26), rng.randf_range(0.28, 0.4))
		var bag := _box(holder, sz, Vector3(rng.randf_range(-0.2, 0.2), y - sz.z / 2.0 - 0.01, rng.randf_range(-0.15, 0.15)), Vector3(PI / 2, rng.randf_range(-0.3, 0.3), 0), null, true)
		bag.mesh = null
		obj.bolsa(bag, sz, "%d-%02d" % [rng.randi_range(100, 900), rng.randi_range(1, 99)])
		for zz in [-0.2, 0.2]:
			_box(holder, Vector3(0.95, 0.012, 0.015), Vector3(0, y - sz.y - 0.02, zz), Vector3.ZERO, m.bungee)
	elif roll < 0.7:  # un ícono o una foto pegada
		_decal(holder, Vector3(rng.randf_range(-0.3, 0.3), y - 0.006, rng.randf_range(-0.25, 0.25)), rng.randi() % 16, 0.22).rotation.x = PI / 2
	if rng.randf() < 0.45:
		_handrail(holder, Vector3(rng.randf_range(-0.35, 0.35), y, rng.randf_range(-0.38, 0.38)), true)


## Barandal corto (azul, como en la estación de verdad). along = a lo largo del módulo.
func _handrail(holder: Node3D, pos: Vector3, along: bool) -> void:
	var r := Node3D.new()
	r.position = pos
	r.rotation = Vector3(PI, PI / 2 if along else 0.0, 0)  # que la U salga de la pared hacia el pasillo
	holder.add_child(r)
	var w := 0.42
	var h := w / 2.0
	obj.put(r, obj.tube(PackedVector3Array([Vector3(-h, 0, 0), Vector3(-h, 0.05, 0), Vector3(-h + 0.03, 0.07, 0), Vector3(h - 0.03, 0.07, 0), Vector3(h, 0.05, 0), Vector3(h, 0, 0)]), 0.013, 10), Vector3.ZERO, m.rail)


## Cables que cruzan los racks, laptops en sus brazos y bolsas: el desorden de la estación real.
func _clutter(root: Node3D, z0: float, z1: float, ruso: bool) -> void:
	var z := z0
	while z < z1 - 0.8:
		# Manojo de cables pegado a una pared, que se pandea un poco hacia el pasillo.
		var wall: Vector3 = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT][rng.randi() % 4]
		var across := Vector3(wall.y, -wall.x, 0)  # a lo ancho de esa pared
		var run := minf(rng.randf_range(0.8, 2.2), z1 - z)
		var a := wall * (RACK - 0.04) + across * rng.randf_range(-0.9, 0.9) + Vector3(0, 0, z)
		var b := wall * (RACK - 0.04) + across * rng.randf_range(-0.9, 0.9) + Vector3(0, 0, z + run)
		obj.cables(root, a, b, rng.randi_range(2, 5), rng.randf_range(0.08, 0.22), -wall)
		z += rng.randf_range(0.5, 1.4)
	if not ruso:
		z = z0 + rng.randf_range(0.5, 2.0)
		while z < z1 - 0.3:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			# Laptop sobre una repisa atornillada al rack, con la pantalla hacia el pasillo.
			_box(root, Vector3(0.36, 0.02, 0.42), Vector3(side * 0.98, -0.32, z), Vector3.ZERO, m.panel_gris)
			var lap := Node3D.new()
			lap.position = Vector3(side * 0.96, -0.3, z)
			lap.rotation = Vector3(0, -side * PI / 2 + rng.randf_range(-0.2, 0.2), 0)
			root.add_child(lap)
			obj.laptop(lap)
			z += rng.randf_range(3.0, 5.0)


## Donde hay ventana, en vez de panel ponemos un marco que deja ver hacia afuera.
func _window_frame_panels(root: Node3D, z: float, ruso := false) -> void:
	var mat: Material = m.panel_ruso if ruso else m.panel
	for side in [-1.0, 1.0]:
		for dz in [-0.41, 0.41]:
			_box(root, Vector3(0.3, 1.0, 0.16), Vector3(side * (RACK + 0.15), 0, z + dz), Vector3.ZERO, mat, true)
		for dy in [-0.42, 0.42]:
			_box(root, Vector3(0.3, 0.16, 0.56), Vector3(side * (RACK + 0.15), dy, z), Vector3.ZERO, mat, true)


## Esquinas en diagonal: hacen que el pasillo sea octagonal. Algunas llevan tira de luz.
## En los módulos rusos van tubos azules por las esquinas.
func _corners(root: Node3D, z0: float, z1: float, kind: String) -> void:
	var length := z1 - z0
	var strip: Material = m.strip_pink if kind == "invernadero" else m.strip
	var ruso := kind in RUSOS
	for i in 4:
		var a := PI / 4 + i * PI / 2
		var p := Vector3(cos(a), sin(a), 0) * 1.32
		_box(root, Vector3(0.95, 0.05, length), Vector3(p.x, p.y, (z0 + z1) / 2.0), Vector3(0, 0, a - PI / 2), m.panel_ruso if ruso else m.panel2, true)
		if ruso:
			for k in 2:
				var pp := Vector3(cos(a + (k - 0.5) * 0.35), sin(a + (k - 0.5) * 0.35), 0) * 1.26
				_cyl(root, 0.03, length, Vector3(pp.x, pp.y, (z0 + z1) / 2.0), Vector3(PI / 2, 0, 0), m.pipe if k == 0 else m.metal)
		elif i % 2 == 0:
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

func _exterior(n1: Vector3, n2: Vector3, n3: Vector3, nr: Vector3) -> void:
	# La viga larga (como la de la ISS): va de lado a lado encima del laboratorio,
	# con cuatro pares de alas solares grandes en las puntas y radiadores blancos en medio.
	var truss := Node3D.new()
	truss.name = "Viga"
	truss.position = TRUSS
	outside.add_child(truss)
	var half := TRUSS_HALF
	var h := 1.0  # media sección de la viga
	# Choque: una caja invisible del tamaño de la viga (te puedes agarrar de cualquier parte).
	var hit := _box(truss, Vector3(half * 2.0, h * 2.0, h * 2.0), Vector3.ZERO, Vector3.ZERO, null, true)
	hit.mesh = null
	for c in [Vector2(-h, -h), Vector2(h, -h), Vector2(-h, h), Vector2(h, h)]:
		_box(truss, Vector3(half * 2.0, 0.12, 0.12), Vector3(0, c.x, c.y), Vector3.ZERO, m.metal)
	# Los tubos de la celosía van en una MultiMesh: son cientos.
	var bars := []
	var x := -half
	while x <= half + 0.01:
		for c in [[Vector3(0, -h, 0), Vector3(0, 0, 0), 2.0 * h], [Vector3(0, h, 0), Vector3(0, 0, 0), 2.0 * h]]:
			bars.append(Transform3D(Basis.from_scale(Vector3(0.07, 0.07, 2.0 * h)), Vector3(x, c[0].y, 0)))
		for zz in [-h, h]:
			bars.append(Transform3D(Basis.from_scale(Vector3(0.07, 2.0 * h, 0.07)), Vector3(x, 0, zz)))
		if x < half - 0.1:
			var diag := sqrt(2.0 * 2.0 + 4.0 * h * h)
			for zz in [-h, h]:
				bars.append(Transform3D(Basis(Vector3.BACK, atan2(2.0 * h, 2.0) * (1 if int(x) % 4 == 0 else -1)) * Basis.from_scale(Vector3(diag, 0.05, 0.05)), Vector3(x + 1.0, 0, zz)))
			for yy in [-h, h]:
				bars.append(Transform3D(Basis(Vector3.UP, atan2(2.0 * h, 2.0)) * Basis.from_scale(Vector3(diag, 0.05, 0.05)), Vector3(x + 1.0, yy, 0)))
		x += 2.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = bars.size()
	for i in bars.size():
		mm.set_instance_transform(i, bars[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m.metal
	truss.add_child(mmi)
	# Cajas de equipo pegadas a la viga (baterías, bombas, antenas).
	for i in 44:
		var bx := rng.randf_range(-half + 1.0, half - 1.0)
		if absf(absf(bx) - 26.0) < 6.0:
			continue
		var sz := Vector3(rng.randf_range(0.6, 1.6), rng.randf_range(0.4, 0.8), rng.randf_range(0.5, 1.2))
		_box(truss, sz, Vector3(bx, -h - sz.y / 2.0 if i % 2 else h + sz.y / 2.0, rng.randf_range(-0.5, 0.5)), Vector3.ZERO, [m.hull, m.panel, m.foil][i % 3])
	# Patas que unen la viga con el laboratorio.
	for sx in [-0.9, 0.9]:
		for sz in [-0.9, 0.9]:
			_cyl(outside, 0.08, 1.4, Vector3(sx, R_OUT + 0.5, TRUSS.z + sz), Vector3(sx * 0.2, 0, sz * 0.2), m.metal)
	# Alas solares: cada una son dos mantas de celdas con un mástil en medio.
	for wx in [-30.0, -22.0, 22.0, 30.0]:
		_box(truss, Vector3(1.2, 1.2, 2.6), Vector3(wx, 0, 0), Vector3.ZERO, m.hull)  # la articulación que gira
		for dir in [-1.0, 1.0]:
			var wing := Node3D.new()
			wing.position = Vector3(wx, 0, dir * (h + 0.6))
			wing.rotation = Vector3(0, 0, 0.25 * signf(wx))
			truss.add_child(wing)
			_box(wing, Vector3(0.7, 0.5, 0.8), Vector3(0, 0, dir * 0.4), Vector3.ZERO, m.foil)
			_cyl(wing, 0.06, WING_LEN, Vector3(0, 0, dir * (0.8 + WING_LEN / 2.0)), Vector3(PI / 2, 0, 0), m.mast)
			for bx in [-1.25, 1.25]:
				_box(wing, Vector3(2.2, 0.03, WING_LEN), Vector3(bx, 0, dir * (0.8 + WING_LEN / 2.0)), Vector3.ZERO, m.solar, true)
			_box(wing, Vector3(4.8, 0.08, 0.25), Vector3(0, 0, dir * (0.8 + WING_LEN)), Vector3.ZERO, m.foil)
	# Radiadores: paneles blancos en fila, de canto al sol.
	for rx in [-12.0, 12.0]:
		_box(truss, Vector3(0.4, 0.4, 0.6), Vector3(rx, 0, h + 0.3), Vector3.ZERO, m.metal)
		for k in 7:
			_box(truss, Vector3(0.05, 2.6, 1.55), Vector3(rx, 0.6, h + 0.75 + k * 1.65), Vector3.ZERO, m.radiator, true)
			_box(truss, Vector3(0.08, 0.08, 1.65), Vector3(rx, -0.75, h + 0.75 + k * 1.65), Vector3.ZERO, m.metal)
	# Luces de navegación en las puntas de la viga.
	_blink_light(truss, Vector3(half + 0.3, 0, 0), Color(0.2, 1.0, 0.3), 0.0)
	_blink_light(truss, Vector3(-half - 0.3, 0, 0), Color(1.0, 0.15, 0.1), 0.8)

	# Segmento ruso: alas solares más chicas (azules) a los lados.
	for zc in [nr.z - 8.0, nr.z + 2.3 + 6.0]:
		for side in [-1.0, 1.0]:
			_cyl(outside, 0.05, 2.0, Vector3(side * (R_OUT + 1.0), 0, zc), Vector3(0, 0, PI / 2), m.metal)
			for k in 3:
				_box(outside, Vector3(2.3, 0.03, 2.6), Vector3(side * (R_OUT + 1.4 + 1.15 + k * 2.35), 0, zc), Vector3.ZERO, m.solar_ruso, true)

	# Antena parabólica arriba de COMMS.
	var top := n2 + Vector3(0, R_IN + WALL + 3.5 + WALL, 0)
	_cyl(outside, 0.06, 1.4, top + Vector3(0, 0.7, 0), Vector3.ZERO, m.metal)
	var dish := _sphere(outside, 0.9, top + Vector3(0, 1.45, 0.3), m.panel)
	dish.scale = Vector3(1, 0.3, 1)
	dish.rotation = Vector3(-0.5, 0, 0)
	_cyl(outside, 0.03, 0.9, top + Vector3(0, 1.9, 0.6), Vector3(-0.5, 0, 0), m.dark)
	_blink_light(outside, top + Vector3(0, 2.4, 0.85), Color(1, 1, 1), 0.7)

	# Afuera de la esclusa: luz roja, lámpara que alumbra el casco y barandales dorados
	# que te llevan hasta la viga (como los de las caminatas espaciales de verdad).
	var lock_end := n1 + Vector3.LEFT * (R_IN + WALL + 5.0 + WALL + 0.05)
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
	var ry := R_OUT + 0.08
	for zz in [-0.5, 0.5]:
		_cyl(outside, 0.025, absf(lock_end.x) + 0.6, Vector3(lock_end.x / 2.0 + 0.3, ry, zz), Vector3(0, 0, PI / 2), obj.m.gold)
	for xx in [-0.5, 0.5]:
		_cyl(outside, 0.025, absf(TRUSS.z) + 0.6, Vector3(xx, ry, TRUSS.z / 2.0), Vector3(PI / 2, 0, 0), obj.m.gold)
		_cyl(outside, 0.025, 12.0, Vector3(xx, ry, 8.5), Vector3(PI / 2, 0, 0), obj.m.gold)
	# Ganchos (agarraderas) cada metro a lo largo de los barandales, para que se vea que son para las manos.
	var z := -1.5
	while z > TRUSS.z + 1.0:
		_cyl(outside, 0.02, 0.12, Vector3(0.5, ry - 0.05, z), Vector3.ZERO, obj.m.gold)
		_cyl(outside, 0.02, 0.12, Vector3(-0.5, ry - 0.05, z), Vector3.ZERO, obj.m.gold)
		z -= 1.0

	# El nombre de la estación pintado en el laboratorio, por debajo.
	var name_label := _sign(outside, "ESTACION ALBA", n1 + Vector3(0, -R_OUT - 0.07, TRUSS.z), Vector3.ZERO, 96, Color(0.12, 0.2, 0.45))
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
	obj.bolsa(b, Vector3(0.5, 0.32, 0.35), "CTB %02d\nCARGA" % rng.randi_range(1, 60))
	return b


func _floating_tablet(pos: Vector3) -> void:
	var b := _rigid(pos, Vector3(0.15, 0.3, 0.05), 0.5, Vector3(0.3, 0.03, 0.2))
	obj.tablet(b)


func _floating_food(pos: Vector3) -> void:
	var b := _rigid(pos, Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.5, 0.2, Vector3(0.1, 0.14, 0.03))
	obj.comida(b, [m.food_a, m.food_b][rng.randi() % 2])


## Un patito de hule. Alguien lo trajo de casa.
func _floating_duck(pos: Vector3) -> void:
	var b := _rigid(pos, Vector3(0.1, 0.25, 0.05), 0.2, Vector3(0.17, 0.17, 0.24))
	obj.patito(b)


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
	m.rail = _mat("metal", Color(0.3, 0.5, 0.85), 0.5, Color.BLACK, 0.0, true, Vector2.ONE, 0.3, 0.4)  # aluminio azul, como en la ISS
	# Frentes de rack (texturas/racks: cuatro diseños en una imagen).
	m.racks = []
	for i in 4:
		var rk := _mat("racks", Color.WHITE, 1.0, Color.BLACK, 0.0, false)
		rk.uv1_scale = Vector3(0.5, 0.5, 1)
		rk.uv1_offset = Vector3((i % 2) * 0.5, (i / 2) * 0.5, 0)
		m.racks.append(rk)
	m.bulkhead = _mat("panel_blanco", Color(0.92, 0.92, 0.9), 1.0, Color.BLACK, 0.0, false)
	m.bulkhead.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.panel_ruso = _mat("panel_ruso", Color.WHITE, 1.0)
	m.piso_ruso = _mat("piso_ruso", Color.WHITE, 1.0)
	m.panel_ruso_flat = _mat("panel_ruso", Color(0.92, 0.92, 0.92), 1.0, Color.BLACK, 0.0, false)
	m.panel_ruso_flat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.wall_ruso = _mat("pared_acolchada", Color(0.95, 0.72, 0.6), 1.0, Color.BLACK, 0.0, false, Vector2(6, 3))
	m.panel_gris = _mat("metal", Color(0.55, 0.58, 0.56), 0.5, Color.BLACK, 0.0, true, Vector2.ONE, 0.2, 0.5)
	m.pipe = _mat("metal", Color(0.18, 0.35, 0.75), 0.5, Color.BLACK, 0.0, true, Vector2.ONE, 0.1, 0.45)
	m.strap_blue = _mat("tela", Color(0.25, 0.35, 0.75), 0.3)
	m.velcro = _mat("tela", Color(0.12, 0.12, 0.13), 0.1)
	m.bungee = _mat("", Color(0.08, 0.08, 0.09), 1.0, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.8)
	m.green_led = _mat("", Color(0.2, 1.0, 0.3), 1.0, Color(0.2, 1.0, 0.3), 3.0)
	m.radiator = _mat("panel_blanco", Color(1.05, 1.05, 1.05), 2.0, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.35)
	m.mast = _mat("metal", Color(0.6, 0.6, 0.62), 0.5, Color.BLACK, 0.0, true, Vector2.ONE, 0.8, 0.4)
	m.foil = _mat("metal", Color(1.0, 0.78, 0.45), 0.4, Color.BLACK, 0.0, true, Vector2.ONE, 1.0, 0.3)  # manta dorada (aislante)
	m.solar_ruso = _mat("solar", Color(0.65, 0.8, 1.15), 0.8)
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
	m.solar = _mat("solar", Color(1.35, 0.95, 0.6), 0.8)  # las celdas de la ISS se ven doradas/cobrizas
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
	# Sin luz los ojos no alcanzan a acostumbrarse del todo: se siente oscuro de verdad
	# y casi no rebota luz. Lo que alumbra son las ventanas... y tu linterna (F).
	var we := get_node_or_null("../WorldEnvironment") as WorldEnvironment
	if we:
		var cam := we.camera_attributes as CameraAttributesPractical
		if not cam.has_meta("max_normal"):
			cam.set_meta("max_normal", cam.auto_exposure_max_sensitivity)
			cam.set_meta("min_normal", cam.auto_exposure_min_sensitivity)
		# La sensibilidad mínima pone un límite a qué tanto se "acostumbran los ojos" a lo oscuro:
		# alta = la exposición ya no sube y lo oscuro se queda oscuro de verdad.
		cam.auto_exposure_min_sensitivity = 500.0 if on else cam.get_meta("min_normal")
		cam.auto_exposure_max_sensitivity = 1600.0 if on else cam.get_meta("max_normal")
		var env := we.environment
		if not env.has_meta("ambient_normal"):
			env.set_meta("ambient_normal", env.ambient_light_energy)
		env.sdfgi_energy = 0.15 if on else 1.0
		env.ssil_intensity = 0.4 if on else 1.2
		env.ambient_light_energy = 0.05 if on else env.get_meta("ambient_normal")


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
	# Las lámparas lejanas se apagan solas (no se ven por las paredes) y solo las cercanas dan sombra:
	# así la estación grande no se pone lenta.
	l.distance_fade_enabled = true
	l.distance_fade_begin = 18.0
	l.distance_fade_shadow = 9.0
	l.distance_fade_length = 4.0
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
