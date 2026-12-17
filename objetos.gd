extends RefCounted
## Objetos detallados de la estación: trajes espaciales, patito de hule, bolsas de carga,
## bolsitas de comida, tablet, laptop, cables... Todo hecho con código, con formas suaves
## (cajas de esquinas redondas, cosas torneadas, tubos que se doblan) en vez de cajas.
##
## La estación (station.gd) crea uno de estos y le pide cosas: obj.traje(padre, ...).

var st  # la estación: de ahí sacamos los materiales (st.m) y los ayudantes (_box, _sign, ...)
var m := {}       # materiales propios de los objetos
var cache := {}   # mallas ya hechas (muchas cosas comparten la misma forma)


func _init(station) -> void:
	st = station
	m.suit = st._mat("tela", Color(1.2, 1.2, 1.2), 0.7, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.85)
	m.suit.normal_scale = 0.35  # tela gruesa pero lisa (si no, parece toalla)
	m.glove = st._mat("tela", Color(0.42, 0.44, 0.48), 0.12, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.8)
	m.boot = st._mat("tela", Color(0.75, 0.75, 0.74), 0.5)
	m.boot.normal_scale = 0.4
	m.sole = st._mat("", Color(0.12, 0.12, 0.13), 1.0, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.9)
	m.bearing = st._mat("metal", Color(0.85, 0.86, 0.88), 0.2, Color.BLACK, 0.0, true, Vector2.ONE, 1.0, 0.25)
	m.gold = st._mat("", Color(1.0, 0.72, 0.3), 1.0, Color.BLACK, 0.0, true, Vector2.ONE, 1.0, 0.06)
	m.black_gloss = st._mat("", Color(0.02, 0.02, 0.025), 1.0, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.15)
	m.laptop = st._mat("", Color(0.08, 0.08, 0.085), 1.0, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.55)
	m.black_matte = st._mat("", Color(0.05, 0.05, 0.055), 1.0, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.7)
	m.strap = st._mat("tela", Color(0.25, 0.26, 0.28), 0.08, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.9)
	m.nomex = st._mat("tela", Color(1.08, 1.04, 0.95), 0.8)
	m.nomex.normal_scale = 0.3
	m.label = st._mat("", Color(0.93, 0.93, 0.9), 1.0, Color.BLACK, 0.0, true, Vector2.ONE, 0.0, 0.6)
	m.foil = st._mat("metal", Color(0.9, 0.9, 0.92), 0.15, Color.BLACK, 0.0, true, Vector2.ONE, 1.0, 0.32)
	m.red_stripe = st._mat("tela", Color(0.75, 0.08, 0.06), 0.2)
	m.lens = st._mat("", Color(1, 1, 1), 1.0, Color(1.0, 0.95, 0.85), 0.0, true, Vector2.ONE, 0.0, 0.05)
	# Hule amarillo del patito: brillante, con algo de luz que pasa por dentro (como el hule de verdad).
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(1.0, 0.78, 0.05)
	rubber.roughness = 0.32
	rubber.clearcoat_enabled = true
	rubber.clearcoat = 0.4
	rubber.clearcoat_roughness = 0.2
	rubber.subsurf_scatter_enabled = true
	rubber.subsurf_scatter_strength = 0.35
	m.rubber = rubber
	var beak := rubber.duplicate() as StandardMaterial3D
	beak.albedo_color = Color(1.0, 0.38, 0.03)
	m.beak = beak
	# El casco: burbuja de plástico transparente.
	var visor := StandardMaterial3D.new()
	visor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	visor.albedo_color = Color(0.85, 0.9, 0.95, 0.06)
	visor.roughness = 0.02
	visor.metallic_specular = 1.0
	visor.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.bubble = visor


# ---------------------------------------------------------------- formas

## Caja de esquinas redondas (superelipsoide). "power" alto = más cuadrada; 2 = elipsoide.
func rounded(size: Vector3, power := 6.0) -> Mesh:
	var key := "r%s%s" % [size, power]
	if cache.has(key):
		return cache[key]
	var sm := SphereMesh.new()
	sm.radial_segments = 32
	sm.rings = 20
	var a := sm.get_mesh_arrays()
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var half := size / 2.0
	for i in verts.size():
		var d := verts[i].normalized()
		var sum := pow(absf(d.x / half.x), power) + pow(absf(d.y / half.y), power) + pow(absf(d.z / half.z), power)
		var p := d * pow(sum, -1.0 / power)
		verts[i] = p
		# Normal de la superficie: el gradiente de la fórmula.
		var n := Vector3(signf(p.x) * pow(absf(p.x / half.x), power - 1.0) / half.x,
				signf(p.y) * pow(absf(p.y / half.y), power - 1.0) / half.y,
				signf(p.z) * pow(absf(p.z / half.z), power - 1.0) / half.z)
		norms[i] = n.normalized() if n.length() > 0.0 else d
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	cache[key] = _commit(a)
	return cache[key]


## Una forma "de bulto": esfera deformada por una función (dirección -> radio).
func blob(key: String, radius_of: Callable, segments := 48) -> Mesh:
	if cache.has(key):
		return cache[key]
	var sm := SphereMesh.new()
	sm.radial_segments = segments
	sm.rings = segments / 2
	var a := sm.get_mesh_arrays()
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var d := verts[i].normalized()
		verts[i] = d * float(radius_of.call(d))
	a[Mesh.ARRAY_VERTEX] = verts
	var st2 := SurfaceTool.new()
	st2.create_from_arrays(a)
	st2.generate_normals()
	st2.generate_tangents()
	cache[key] = st2.commit()
	return cache[key]


## Tubo que sigue una línea (cables, mangueras, manijas). Las esquinas se suavizan solas.
func tube(points: PackedVector3Array, r: float, sides := 10) -> Mesh:
	var path := _smooth(points)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_side := Vector3.ZERO
	var rings := []
	for i in path.size():
		var fwd := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := prev_side if prev_side != Vector3.ZERO else fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT)
		side = (side - fwd * side.dot(fwd)).normalized()  # que no se tuerza el tubo
		prev_side = side
		var up := fwd.cross(side)
		var ring := []
		for k in sides + 1:
			var ang := TAU * k / sides
			ring.append(side * cos(ang) + up * sin(ang))
		rings.append(ring)
	for i in path.size() - 1:
		for k in sides:
			var quad := [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]
			for q in quad:
				var n: Vector3 = rings[q[0]][q[1]]
				s.set_normal(n)
				s.set_uv(Vector2(float(q[1]) / sides, float(q[0]) * 0.1))
				s.add_vertex(path[q[0]] + n * r)
	s.generate_tangents()
	return s.commit()


## Pieza torneada: un perfil [(radio, altura), ...] que da la vuelta alrededor del eje Y.
func lathe(key: String, profile: Array, sides := 32) -> Mesh:
	if cache.has(key):
		return cache[key]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var slope := Vector2(b.y - a.y, -(b.x - a.x)).normalized()  # normal del perfil
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var pts := [[a, a0], [b, a0], [b, a1], [a, a0], [b, a1], [a, a1]]
			for p in pts:
				var c := cos(p[1])
				var sn := sin(p[1])
				s.set_normal(Vector3(slope.x * c, slope.y, slope.x * sn))
				s.set_uv(Vector2(p[1] / TAU, p[0].y))
				s.add_vertex(Vector3(p[0].x * c, p[0].y, p[0].x * sn))
	s.generate_tangents()
	cache[key] = s.commit()
	return cache[key]


func _smooth(points: PackedVector3Array) -> PackedVector3Array:
	if points.size() < 3:
		return points
	var out := PackedVector3Array()
	for i in points.size() - 1:
		var p0 := points[maxi(i - 1, 0)]
		var p1 := points[i]
		var p2 := points[i + 1]
		var p3 := points[mini(i + 2, points.size() - 1)]
		var steps := maxi(2, int(p1.distance_to(p2) / 0.04))
		for k in steps:
			var t := float(k) / steps
			# Catmull-Rom: pasa por todos los puntos con curvas suaves.
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(points[points.size() - 1])
	return out


func _commit(a: Array) -> Mesh:
	var s := SurfaceTool.new()
	s.create_from_arrays(a)
	s.generate_tangents()
	return s.commit()


## Pone una malla en el padre.
func put(parent: Node, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func ring(parent: Node, pos: Vector3, r: float, thick: float, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = r - thick
	tm.outer_radius = r + thick
	tm.rings = 48
	tm.ring_segments = 12
	return put(parent, tm, pos, mat, rot)


func capsule(parent: Node, r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 32
	cm.rings = 12
	return put(parent, cm, pos, mat, rot)


func sphere(parent: Node, r: float, pos: Vector3, mat: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 32
	sm.rings = 16
	return put(parent, sm, pos, mat, Vector3.ZERO, scl)


func cylinder(parent: Node, r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 32
	cm.rings = 1
	return put(parent, cm, pos, mat, rot)


# ---------------------------------------------------------------- objetos

## Traje espacial para caminatas (como el de la estación de verdad), colgado en la pared.
## Hacia +Z queda el frente. Mide ~1.75 m; el centro está en la cintura.
func traje(parent: Node3D, commander: bool, name_tag: String) -> void:
	var s: Material = m.suit
	# Torso duro, cubierto de tela blanca, y la parte de abajo.
	put(parent, rounded(Vector3(0.54, 0.46, 0.36), 4.0), Vector3(0, 0.3, 0), s)
	put(parent, rounded(Vector3(0.44, 0.24, 0.32), 3.0), Vector3(0, -0.02, 0.0), s)
	ring(parent, Vector3(0, 0.08, 0), 0.2, 0.018, m.bearing)  # anillo de la cintura
	# Mochila de soporte de vida, con sus paneles y tapas.
	put(parent, rounded(Vector3(0.52, 0.66, 0.24), 6.0), Vector3(0, 0.26, -0.3), s)
	put(parent, rounded(Vector3(0.44, 0.22, 0.05), 6.0), Vector3(0, 0.44, -0.43), s)
	put(parent, rounded(Vector3(0.44, 0.3, 0.05), 6.0), Vector3(0, 0.1, -0.43), s)
	for x in [-0.2, 0.2]:
		cylinder(parent, 0.018, 0.5, Vector3(x, 0.26, -0.42), m.bearing)
	# Caja de control en el pecho: pantallita, perillas y la válvula de purga.
	var dcm := Node3D.new()
	dcm.position = Vector3(0, 0.2, 0.25)
	dcm.rotation = Vector3(-0.25, 0, 0)
	parent.add_child(dcm)
	put(dcm, rounded(Vector3(0.28, 0.13, 0.12), 6.0), Vector3.ZERO, s)
	put(dcm, rounded(Vector3(0.1, 0.035, 0.005), 6.0), Vector3(-0.05, 0.035, 0.061), st.m.screen_green)
	for i in 3:
		put(dcm, lathe("perilla", [Vector2(0.0, 0.03), Vector2(0.016, 0.03), Vector2(0.018, 0.0), Vector2(0.0, 0.0)], 16), Vector3(0.05 + i * 0.035, 0.066, 0.0), [st.m.blue, st.m.red, m.black_matte][i])
	cylinder(dcm, 0.012, 0.06, Vector3(-0.12, 0.0, 0.07), st.m.rail, Vector3(PI / 2, 0, 0))
	# Gancho de seguridad colgando de la cintura.
	put(parent, tube(PackedVector3Array([Vector3(0.18, 0.02, 0.17), Vector3(0.22, -0.08, 0.2), Vector3(0.2, -0.18, 0.18)]), 0.008), Vector3.ZERO, m.bearing)
	# Cuello y casco: burbuja transparente, cubierta blanca, visera dorada medio subida y lámparas.
	ring(parent, Vector3(0, 0.55, 0.02), 0.14, 0.02, m.bearing)
	sphere(parent, 0.13, Vector3(0, 0.68, 0.02), m.black_matte)  # adentro, oscuro
	sphere(parent, 0.165, Vector3(0, 0.69, 0.03), m.bubble)
	var cover := SphereMesh.new()
	cover.radius = 0.178
	cover.height = 0.178
	cover.is_hemisphere = true
	cover.radial_segments = 48
	cover.rings = 16
	put(parent, cover, Vector3(0, 0.7, 0.0), s, Vector3(-0.55, 0, 0))
	var visor := cover.duplicate() as SphereMesh
	visor.radius = 0.172
	visor.height = 0.172
	put(parent, visor, Vector3(0, 0.69, 0.03), m.gold, Vector3(0.55, 0, 0))
	for x in [-1.0, 1.0]:
		var lamp := Node3D.new()
		lamp.position = Vector3(x * 0.17, 0.74, 0.03)
		parent.add_child(lamp)
		put(lamp, rounded(Vector3(0.05, 0.06, 0.11), 5.0), Vector3.ZERO, m.black_matte)
		cylinder(lamp, 0.018, 0.01, Vector3(0, 0, 0.056), m.lens, Vector3(PI / 2, 0, 0))
		cylinder(lamp, 0.006, 0.08, Vector3(-x * 0.02, -0.045, -0.01), m.bearing)
	put(parent, rounded(Vector3(0.05, 0.04, 0.07), 5.0), Vector3(0.12, 0.84, 0.0), m.black_matte)  # cámara
	# Brazos: hombro, codo y muñeca con anillos de metal; guantes con dedos.
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.3, 0.4, 0)
		arm.rotation = Vector3(0.1, 0, side * 0.28)
		parent.add_child(arm)
		ring(arm, Vector3(0, 0, 0), 0.085, 0.016, m.bearing, Vector3(0, 0, PI / 2))
		capsule(arm, 0.075, 0.36, Vector3(0, -0.17, 0), s)
		ring(arm, Vector3(0, -0.34, 0), 0.072, 0.012, m.bearing)
		capsule(arm, 0.068, 0.32, Vector3(0, -0.49, 0.01), s)
		ring(arm, Vector3(0, -0.64, 0.01), 0.06, 0.013, st.m.red if side < 0 else st.m.blue)
		var hand := Node3D.new()
		hand.position = Vector3(0, -0.72, 0.01)
		arm.add_child(hand)
		put(hand, rounded(Vector3(0.05, 0.11, 0.095), 3.5), Vector3.ZERO, m.glove)
		for f in 4:
			capsule(hand, 0.012, 0.075, Vector3(-0.012, -0.075, -0.034 + f * 0.023), m.glove, Vector3(0, 0, side * 0.15))
		capsule(hand, 0.013, 0.06, Vector3(side * 0.03, -0.02, 0.045), m.glove, Vector3(0.6, 0, side * 0.5))
		if side < 0:  # espejito y lista de pasos en la muñeca izquierda
			put(hand, rounded(Vector3(0.012, 0.07, 0.09), 6.0), Vector3(side * 0.05, 0.13, 0), m.label)
		if commander:
			ring(arm, Vector3(0, -0.12, 0), 0.077, 0.012, m.red_stripe)
	# Piernas con rodillas, franjas rojas si es el comandante, y botas con suela.
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.11, -0.1, 0)
		leg.rotation = Vector3(0, 0, side * 0.04)
		parent.add_child(leg)
		capsule(leg, 0.092, 0.48, Vector3(0, -0.22, 0), s)
		ring(leg, Vector3(0, -0.06, 0), 0.094, 0.012, m.bearing)
		ring(leg, Vector3(0, -0.45, 0), 0.084, 0.012, m.suit)
		capsule(leg, 0.083, 0.44, Vector3(0, -0.64, 0.01), s)
		if commander:
			for y in [-0.18, -0.26, -0.6]:
				ring(leg, Vector3(0, y, 0), 0.094 if y > -0.3 else 0.085, 0.012, m.red_stripe)
		put(leg, rounded(Vector3(0.13, 0.13, 0.28), 4.0), Vector3(0, -0.9, 0.05), m.boot)
		put(leg, rounded(Vector3(0.135, 0.03, 0.29), 6.0), Vector3(0, -0.965, 0.05), m.sole)
	var tag: Label3D = st._sign(parent, name_tag, Vector3(0, 0.42, 0.185), Vector3.ZERO, 14, Color(0.15, 0.15, 0.2))
	tag.position.z = 0.183


## Patito de hule, como el de una tina. Cuerpo con la cola levantada, cabeza, pico, alas y ojos.
func patito(parent: Node3D) -> void:
	var body := blob("patito", func(d: Vector3) -> float:
		var e := Vector3(0.075, 0.058, 0.092)  # medio ancho, medio alto, medio largo
		var r := 1.0 / sqrt(pow(d.x / e.x, 2.0) + pow(d.y / e.y, 2.0) + pow(d.z / e.z, 2.0))
		# Cola: atrás y arriba el cuerpo sube en punta.
		r += 0.035 * smoothstep(-0.2, -0.85, d.z) * smoothstep(-0.1, 0.6, d.y)
		# Pecho redondo y abajo plano (para que flote derechito en la tina).
		r += 0.01 * smoothstep(0.3, 0.9, d.z) * (1.0 - absf(d.y))
		r *= 1.0 - 0.25 * smoothstep(-0.4, -0.9, d.y)
		return r)
	put(parent, body, Vector3.ZERO, m.rubber)
	sphere(parent, 0.05, Vector3(0, 0.078, 0.048), m.rubber, Vector3(1.0, 0.98, 1.05))  # cabeza
	sphere(parent, 0.03, Vector3(0, 0.04, 0.05), m.rubber, Vector3(1.4, 1.0, 1.0))      # cuello
	# Pico: ancho y plano, con la boquita entreabierta.
	put(parent, rounded(Vector3(0.05, 0.014, 0.042), 2.6), Vector3(0, 0.072, 0.1), m.beak, Vector3(-0.12, 0, 0))
	put(parent, rounded(Vector3(0.042, 0.01, 0.034), 2.6), Vector3(0, 0.061, 0.095), m.beak, Vector3(0.12, 0, 0))
	# Alas pegadas a los lados.
	for x in [-1.0, 1.0]:
		var wing := blob("ala", func(d: Vector3) -> float:
			return 1.0 / sqrt(pow(d.x / 0.012, 2.0) + pow(d.y / 0.032, 2.0) + pow(d.z / 0.05, 2.0)), 24)
		put(parent, wing, Vector3(x * 0.068, 0.012, -0.012), m.rubber, Vector3(0.35, x * 0.12, 0))
		# Ojos negros brillantes con un puntito claro.
		sphere(parent, 0.0105, Vector3(x * 0.03, 0.095, 0.086), m.black_gloss)
		sphere(parent, 0.003, Vector3(x * 0.031, 0.1, 0.095), m.label)


## Bolsa de carga de tela (como las de la estación): esquinas suaves, correas, asa, cierre y etiqueta.
func bolsa(parent: Node3D, size: Vector3, code: String) -> void:
	put(parent, rounded(size, 7.0), Vector3.ZERO, m.nomex)
	# Dos correas que le dan la vuelta.
	for x in [-0.25, 0.25]:
		put(parent, rounded(Vector3(0.035, size.y + 0.022, size.z + 0.022), 7.0), Vector3(x * size.x, 0, 0), m.strap)
	# Cierre alrededor de la tapa.
	put(parent, rounded(Vector3(size.x * 0.9, 0.006, size.z * 0.9), 12.0), Vector3(0, size.y * 0.5, 0), m.strap)
	# Asa arriba.
	put(parent, tube(PackedVector3Array([Vector3(-0.07, size.y * 0.5, 0), Vector3(-0.05, size.y * 0.5 + 0.035, 0), Vector3(0.05, size.y * 0.5 + 0.035, 0), Vector3(0.07, size.y * 0.5, 0)]), 0.008, 8), Vector3.ZERO, m.strap)
	# Etiqueta en una mica al frente.
	put(parent, rounded(Vector3(size.x * 0.35, size.y * 0.35, 0.004), 10.0), Vector3(size.x * 0.12, 0, size.z * 0.5 + 0.002), m.label)
	var t: Label3D = st._sign(parent, code, Vector3(size.x * 0.12, 0, size.z * 0.5 + 0.005), Vector3.ZERO, 8, Color(0.1, 0.1, 0.15))
	t.pixel_size = 0.0012


## Bolsita de comida: aluminio arrugado, etiqueta de color y una válvula para el agua.
func comida(parent: Node3D, color_mat: Material) -> void:
	put(parent, rounded(Vector3(0.1, 0.14, 0.022), 3.2), Vector3.ZERO, m.foil)
	put(parent, rounded(Vector3(0.08, 0.06, 0.024), 8.0), Vector3(0, 0.01, 0), color_mat)
	put(parent, lathe("valvula", [Vector2(0, 0.025), Vector2(0.008, 0.025), Vector2(0.01, 0.0), Vector2(0, 0)], 12), Vector3(0.025, 0.07, 0), m.label)


## Tablet en funda de hule, con su pantalla.
func tablet(parent: Node3D) -> void:
	put(parent, rounded(Vector3(0.28, 0.02, 0.19), 8.0), Vector3.ZERO, m.black_matte)
	put(parent, rounded(Vector3(0.24, 0.004, 0.155), 12.0), Vector3(0, 0.009, 0), st.m.screen_blue)
	put(parent, tube(PackedVector3Array([Vector3(-0.14, 0, -0.06), Vector3(-0.17, 0, -0.03), Vector3(-0.17, 0, 0.03), Vector3(-0.14, 0, 0.06)]), 0.006, 8), Vector3.ZERO, m.strap)


## Laptop abierta en un brazo pegado a la pared (en la estación hay laptops por todos lados).
func laptop(parent: Node3D) -> void:
	st._box(parent, Vector3(0.34, 0.022, 0.24), Vector3.ZERO, Vector3.ZERO, m.laptop)
	st._box(parent, Vector3(0.29, 0.004, 0.1), Vector3(0, 0.012, 0.02), Vector3.ZERO, m.black_matte)  # teclado
	st._box(parent, Vector3(0.07, 0.003, 0.045), Vector3(0, 0.012, 0.09), Vector3.ZERO, m.black_gloss)  # touchpad
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.011, -0.12)
	lid.rotation = Vector3(-1.85, 0, 0)  # abierta un poco más de 90 grados
	parent.add_child(lid)
	st._box(lid, Vector3(0.34, 0.012, 0.24), Vector3(0, 0, 0.12), Vector3.ZERO, m.laptop)
	st._box(lid, Vector3(0.3, 0.002, 0.19), Vector3(0, -0.007, 0.12), Vector3.ZERO, st.m.screen_blue)  # la pantalla va del lado del teclado
	# Brazo articulado que la sostiene.
	put(parent, tube(PackedVector3Array([Vector3(0, -0.01, 0), Vector3(0, -0.12, 0.05), Vector3(0, -0.22, 0.0), Vector3(0, -0.3, -0.05)]), 0.012), Vector3.ZERO, m.bearing)


## Manija en forma de U (para los cajones y paneles).
func manija(parent: Node3D, pos: Vector3, width: float, rot := Vector3.ZERO) -> void:
	var h := width / 2.0
	var mi := put(parent, tube(PackedVector3Array([Vector3(-h, 0, 0), Vector3(-h, 0.025, 0), Vector3(-h + 0.015, 0.035, 0), Vector3(h - 0.015, 0.035, 0), Vector3(h, 0.025, 0), Vector3(h, 0, 0)]), 0.007, 8), pos, m.bearing, rot)
	mi.name = "Manija"


## Un manojo de cables de colores que cuelgan un poquito entre dos puntos.
## "down" es hacia dónde cuelgan (en la estación, hacia el pasillo: no hay gravedad, pero se pandean igual).
func cables(parent: Node3D, a: Vector3, b: Vector3, count := 4, sag := 0.06, down := Vector3(0, -1, 0)) -> void:
	var mats: Array = [m.black_matte, st.m.red, st.m.blue, m.strap, m.label]
	for i in count:
		var off := down.cross((b - a).normalized()).normalized() * (i * 0.02) + down * ((i % 2) * 0.012)
		var pts := PackedVector3Array()
		for k in 9:
			var t := k / 8.0
			pts.append(a.lerp(b, t) + off + down * sag * sin(t * PI) * (1.0 + i * 0.15))
		put(parent, tube(pts, 0.007, 6), Vector3.ZERO, mats[i % mats.size()])
