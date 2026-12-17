extends CanvasLayer
## Las misiones del día y los niveles.
##
## Cada nivel es un lugar (Júpiter, el Sol, el agujero negro) con 3 misiones distintas.
## Hay dos tipos de misión:
##   "ordenar": agarra cosas sueltas (clic izquierdo) y llévalas a su cajón,
##   "puntos": ve a ciertos lugares y usa lo que hay ahí (clic, o mantener el clic "tiempo" segundos).
## La tercera misión siempre es AFUERA y se abre al terminar las otras dos.
## Cuando las tres están listas, vas a la terminal del puente y viajas al siguiente nivel.
##
## Para cambiar o agregar misiones, edita NIVELES. Las posiciones son metros dentro de
## cada módulo: x/y van de -1 a 1 (el centro del pasillo es 0) y z es qué tan adentro.
## Si el módulo es "", la posición es afuera de la estación.

const Espacio := preload("res://espacio.gd")
const Estacion := preload("res://station.gd")
const Jugador := preload("res://player.gd")
const FONT := preload("res://ui/fuente/VT323-Regular.ttf")
const VERDE := Color(0.35, 1.0, 0.45)
const HOLE_PULL := 0.35    # qué tan fuerte te jala el agujero negro cuando estás afuera (m/s²)

const NIVELES := [
	{
		"destino": "jupiter", "nombre": "JUPITER",
		"misiones": [
			{"tipo": "ordenar", "texto": "GUARDA LA COMIDA QUE FLOTA EN LA COCINA", "corto": "COMIDA",
				"cosa": "comida", "n": 4, "modulo": "COCINA", "cajon": ["ALMACEN", Vector3(0, -0.95, 1.4)], "cajon_texto": "COMIDA"},
			{"tipo": "puntos", "texto": "CAMBIA LOS 3 FILTROS DE AIRE", "corto": "FILTROS",
				"etiqueta": "FILTRO", "verbo": "CAMBIAR", "tiempo": 0.0,
				"lugares": [["LAB-1", Vector3(0, -1.08, 4.0)], ["GIMNASIO", Vector3(0, 1.08, 3.2)], ["DORMITORIOS", Vector3(0, -1.08, 3.5)]]},
			{"tipo": "puntos", "texto": "REPARA EL PANEL SOLAR (AFUERA, EN LA VIGA)", "corto": "REPARAR AFUERA",
				"etiqueta": "AVERIA", "verbo": "REPARAR", "tiempo": 3.0, "lugares": [["", Vector3(-22.0, 4.6, -6.5)]]},
		],
	},
	{
		"destino": "sol", "nombre": "EL SOL",
		"misiones": [
			{"tipo": "puntos", "texto": "HAZ EJERCICIO: 8 SEGUNDOS EN LA BICI DEL GIMNASIO", "corto": "EJERCICIO",
				"etiqueta": "BICI", "verbo": "PEDALEAR", "tiempo": 8.0, "lugares": [["GIMNASIO", Vector3(0.75, -0.2, 3.3)]]},
			{"tipo": "puntos", "texto": "TOMA 3 FOTOS DEL SOL DESDE LAS VENTANAS", "corto": "FOTOS",
				"etiqueta": "CAMARA", "verbo": "TOMAR FOTO", "tiempo": 0.0,
				"lugares": [["HAB", Vector3(0, 1.08, 2.0)], ["PUENTE", Vector3(0, 1.08, 4.0)], ["LAB-1", Vector3(0, 1.08, 1.5)]]},
			{"tipo": "puntos", "texto": "LIMPIA 3 PANELES SOLARES QUEMADOS (AFUERA, EN LA VIGA)", "corto": "LIMPIAR PANELES",
				"etiqueta": "QUEMADO", "verbo": "LIMPIAR", "tiempo": 1.5,
				"lugares": [["", Vector3(-22.0, 4.6, -6.5)], ["", Vector3(-30.0, 4.6, -6.5)], ["", Vector3(22.0, 4.6, -6.5)]]},
		],
	},
	{
		"destino": "agujero", "nombre": "AGUJERO NEGRO",
		"misiones": [
			{"tipo": "ordenar", "texto": "ENCUENTRA LAS 3 FOTOS PERDIDAS DE IBARRA", "corto": "FOTOS DE IBARRA",
				"cosa": "foto", "n": 3, "modulo": "DORMITORIOS", "cajon": ["HAB", Vector3(0, -0.95, 4.6)], "cajon_texto": "IBARRA"},
			{"tipo": "puntos", "texto": "REINICIA LOS 3 BREAKERS DE EMERGENCIA", "corto": "BREAKERS",
				"etiqueta": "BREAKER", "verbo": "REINICIAR", "tiempo": 0.0,
				"lugares": [["ALMACEN", Vector3(0, 1.08, 4.4)], ["COMMS", Vector3(0, -1.08, 2.8)], ["TALLER", Vector3(0, 1.08, 1.5)]]},
			{"tipo": "puntos", "texto": "REPARA LA LUZ DE LA PUNTA DE LA VIGA. NO TE SUELTES", "corto": "REPARAR AFUERA",
				"etiqueta": "AVERIA", "verbo": "REPARAR", "tiempo": 3.0, "lugares": [["", Vector3(-33.5, 4.6, -6.5)]]},
		],
	},
	{
		# Último día. Cada vez que el haz pasa por la estación, todo retumba. El primer golpe tumba la luz.
		"destino": "pulsar", "nombre": "PULSAR",
		"misiones": [
			{"tipo": "puntos", "texto": "SE FUE LA LUZ. REINICIA LOS 3 GENERADORES (F: LINTERNA)", "corto": "GENERADORES",
				"etiqueta": "GENERADOR", "verbo": "REINICIAR", "tiempo": 2.0,
				"lugares": [["CARGA", Vector3(0, 1.08, 9.0)], ["LAB-3", Vector3(0, -1.08, 9.5)], ["ALMACEN", Vector3(0, 1.08, 4.5)]]},
			{"tipo": "ordenar", "texto": "GUARDA LOS 3 DOSIMETROS DEL LAB-2 EN LA ESCLUSA", "corto": "DOSIMETROS",
				"cosa": "dosimetro", "n": 3, "modulo": "LAB-2", "cajon": ["ESCLUSA", Vector3(0, -0.95, 2.6)], "cajon_texto": "DOSIMETROS"},
			{"tipo": "puntos", "texto": "ARREGLA LA ANTENA EN LA PUNTA DE LA VIGA. EL HAZ EMPUJA: AGARRATE", "corto": "ANTENA AFUERA",
				"etiqueta": "ANTENA", "verbo": "ARREGLAR", "tiempo": 4.0, "lugares": [["", Vector3(33.5, 4.6, -6.5)]]},
		],
	},
]

@onready var estacion: Estacion = $"../Estacion"
@onready var espacio: Node3D = $"../Espacio"
@onready var player: Jugador = $"../Jugador"

var nivel := 0
var progreso := [0, 0, 0]    # cuántas cosas lleva cada misión
var sparks := []            # luces de los lugares de afuera que parpadean: [luz, estado]
var cargando: Node3D = null # la cosa que traes en la mano
var objetos: Array[Node] = []
var was_clicking := false
var typing := 0.0           # efecto de máquina de escribir en la terminal
var viajando := 0.0         # pantalla negra entre niveles

var lista: Label            # las misiones, arriba a la derecha
var pista: Label            # qué hace el clic izquierdo ahora mismo
var term: ColorRect         # la terminal en grande
var term_text: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 4
	var theme := Theme.new()
	theme.default_font = FONT
	lista = _label(theme, 12, Color(VERDE, 0.85))
	lista.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	lista.offset_left = -200
	lista.offset_right = -6
	lista.offset_top = 4
	lista.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lista.add_theme_constant_override("line_spacing", -4)
	pista = _label(theme, 14, Color(1, 1, 1, 0.9))
	pista.set_anchors_preset(Control.PRESET_CENTER)
	pista.offset_left = -170
	pista.offset_right = 170
	pista.offset_top = 14
	pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pista.add_theme_color_override("font_shadow_color", Color.BLACK)
	term = ColorRect.new()
	term.color = Color(0.0, 0.05, 0.02, 0.96)
	term.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(term)
	term_text = _label(theme, 16, VERDE)
	term_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	term_text.offset_left = 20
	term_text.offset_top = 14
	term_text.offset_right = -20
	term_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	term_text.add_theme_constant_override("line_spacing", -3)
	term_text.reparent(term)


func _label(theme: Theme, size: int, color: Color) -> Label:
	var l := Label.new()
	l.theme = theme
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	add_child(l)
	return l


# ---------------------------------------------------------------- niveles

func start_level(n: int, save := true) -> void:
	nivel = n
	if save:
		preload("res://titulo.gd").save_day(n)
	progreso = [0, 0, 0]
	sparks.clear()
	for o in objetos:
		if is_instance_valid(o):
			o.queue_free()
	objetos.clear()
	cargando = null
	espacio.build(NIVELES[nivel].destino)
	# En el pulsar se va la luz desde que llegas (hasta que reinicias los generadores).
	estacion.set_apagon(NIVELES[nivel].destino == "pulsar")
	for i in 3:
		var mi: Dictionary = NIVELES[nivel].misiones[i]
		if mi.tipo == "ordenar":
			_spawn_things(mi, i)
		else:
			for l in mi.lugares:
				_spawn_spot(l[0], l[1], mi, i)
	player.global_transform = player.spawn
	player.velocity = Vector3.ZERO
	player.holding = false


func _goal(i: int) -> int:
	var mi: Dictionary = NIVELES[nivel].misiones[i]
	return mi.n if mi.tipo == "ordenar" else mi.lugares.size()


func _done() -> Array:
	return [progreso[0] >= _goal(0), progreso[1] >= _goal(1), progreso[2] >= _goal(2)]


func _all_done() -> bool:
	return not _done().has(false)


func _travel() -> void:
	close_terminal()
	viajando = 3.0
	Sonido.play("viaje")


# ---------------------------------------------------------------- cosas de las misiones

func _module(mod_name: String) -> Node3D:
	return estacion.get_node("Detalles/" + mod_name)


func _spawn_things(o: Dictionary, index: int) -> void:
	var mod := _module(o.modulo)
	var length: float = mod.get_meta("largo")
	var rng := RandomNumberGenerator.new()
	rng.seed = nivel
	for i in o.n:
		var pos := mod.global_transform * Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.4, 0.4), 1.0 + (length - 1.8) * i / float(o.n - 1))
		var b := estacion._rigid(pos, Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.6, 0.2, Vector3(0.25, 0.25, 0.25))
		match o.cosa:
			"comida":
				var f := Node3D.new()
				f.scale = Vector3.ONE * 1.7  # una bolsa grande de comida
				b.add_child(f)
				estacion.obj.comida(f, estacion.m.food_a if i % 2 else estacion.m.food_b)
			"foto":
				estacion._box(b, Vector3(0.2, 0.15, 0.01), Vector3.ZERO, Vector3.ZERO, estacion.m.photo)
			"dosimetro":
				estacion._box(b, Vector3(0.12, 0.2, 0.06), Vector3.ZERO, Vector3.ZERO, estacion.m.stripes)
				estacion._box(b, Vector3(0.08, 0.06, 0.01), Vector3(0, 0.04, 0.031), Vector3.ZERO, estacion.m.screen_green)
		b.set_meta("cosa", true)
		objetos.append(b)
	# El cajón donde se guardan.
	var c := estacion._box(_module(o.cajon[0]), Vector3(0.7, 0.4, 0.6), o.cajon[1], Vector3.ZERO, estacion.m.stripes, true)
	estacion._box(c, Vector3(0.6, 0.02, 0.5), Vector3(0, 0.2, 0), Vector3.ZERO, estacion.m.dark)
	estacion._sign(c, "CAJON\n" + o.cajon_texto, Vector3(0, 0.23, 0), Vector3(-PI / 2, 0, 0), 20, Color(0.1, 0.1, 0.1))
	c.get_child(0).set_meta("cajon", index)
	objetos.append(c)


## Un lugar de una misión: adentro es un aparato con foco rojo; afuera, una caja de avería que echa chispas.
func _spawn_spot(module: String, pos: Vector3, mi: Dictionary, index: int) -> void:
	var outside := module == ""
	var parent: Node = estacion if outside else _module(module)
	var state := {"mision": index, "tiempo": 0.0, "listo": false}
	var d: MeshInstance3D
	var s := 1.0 if outside else -signf(pos.y)  # hacia dónde queda el pasillo (el aparato está en el piso o en el techo)
	if outside:
		d = estacion._box(parent, Vector3(0.6, 0.35, 0.6), pos, Vector3(0.2, 0.4, 0), estacion.m.panel, true)
		estacion._box(d, Vector3(0.4, 0.05, 0.4), Vector3(0, 0.19, 0), Vector3.ZERO, estacion.m.vent)
		estacion._sign(d, mi.etiqueta, Vector3(0, 0.22, 0), Vector3(-PI / 2, 0, 0), 32, Color(0.9, 0.1, 0.05))
	else:
		d = estacion._box(parent, Vector3(0.4, 0.2, 0.3), pos, Vector3.ZERO, estacion.m.dark, true)
		state.bulb = estacion._box(d, Vector3(0.12, 0.06, 0.12), Vector3(0, 0.1 * s, -0.07), Vector3.ZERO, estacion.m.red_light)
		estacion._sign(d, mi.etiqueta, Vector3(0, 0.105 * s, 0.07), Vector3(-PI / 2 * s, 0, 0), 16, Color(0.9, 0.9, 0.9))
	var l := estacion._light(d, Vector3(0, (0.6 if outside else 0.3) * s, 0), Color(1, 0.15, 0.1), 0.5, 5.0 if outside else 2.0)
	state.luz = l
	if outside:
		l.light_cull_mask = 2
		for v in d.find_children("*", "VisualInstance3D", true, false):
			v.layers = 2  # está afuera: la ilumina la luz del espacio
		d.layers = 2
		sparks.append(state)
	d.get_child(0).set_meta("punto", state)
	objetos.append(d)


func _finish_spot(state: Dictionary) -> void:
	state.listo = true
	state.luz.light_color = Color(0.2, 1.0, 0.3)
	state.luz.light_energy = 0.8
	if state.has("bulb"):
		state.bulb.material_override = estacion.m.green_light
	progreso[state.mision] += 1
	_sound_progress(state.mision)
	if NIVELES[nivel].destino == "pulsar" and state.mision == 0 and progreso[0] >= _goal(0):
		estacion.set_apagon(false)  # ¡regresó la luz!


# ---------------------------------------------------------------- lo que pasa cada momento

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if viajando > 0.0:
		_travel_screen(delta)
		return
	var t := Time.get_ticks_msec() / 1000.0
	var clicking := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var click := clicking and not was_clicking
	was_clicking = clicking
	var ray: RayCast3D = player.ray
	ray.force_raycast_update()
	var hit: Object = ray.get_collider()
	# Si una cosa quedó medio metida en la pared, el rayo pega en la pared: basta con apuntarle cerca.
	var near := _thing_in_sight()
	if near and cargando == null and not (hit and hit.is_in_group("terminal")):
		hit = near
	var hint := ""
	var done := _done()

	if hit and hit.is_in_group("terminal"):
		hint = "CLIC IZQ: USAR TERMINAL"
		if click:
			open_terminal()
	elif hit and hit.has_meta("cosa") and cargando == null:
		hint = "CLIC IZQ: AGARRAR"
		if click:
			_pick(hit)
	elif hit and hit.has_meta("cajon") and cargando:
		hint = "CLIC IZQ: GUARDAR"
		if click:
			cargando.queue_free()
			cargando = null
			progreso[hit.get_meta("cajon")] += 1
			Sonido.play("guardar")
			_sound_progress(hit.get_meta("cajon"))
	elif hit and hit.has_meta("punto") and not hit.get_meta("punto").listo:
		var state: Dictionary = hit.get_meta("punto")
		var mi: Dictionary = NIVELES[nivel].misiones[state.mision]
		if state.mision == 2 and not (done[0] and done[1]):
			hint = "PRIMERO TERMINA LAS MISIONES 1 Y 2"
		elif mi.tiempo <= 0.0:
			hint = "CLIC IZQ: " + mi.verbo
			if click:
				_finish_spot(state)
		else:
			hint = "MANTEN CLIC IZQ: %s %d%%" % [mi.verbo, int(state.tiempo / mi.tiempo * 100.0)]
			if clicking:
				state.tiempo += delta
				Sonido.reparando = true
				if state.tiempo >= mi.tiempo:
					_finish_spot(state)
	elif cargando:
		var mi: Dictionary = NIVELES[nivel].misiones[0]
		hint = "LLEVALO AL CAJON EN %s (RAYAS AMARILLAS)" % mi.cajon[0]

	# Lo de afuera echa chispas (parpadea) hasta que lo arreglas.
	for st in sparks:
		if not st.listo:
			st.luz.light_energy = 2.0 if fmod(t * 7.0 + st.luz.position.x, 1.0) < 0.3 and fmod(t, 1.3) < 0.7 else 0.2

	# En el agujero negro, si estás afuera y suelto, te va jalando.
	if NIVELES[nivel].destino == "agujero" and not estacion.is_inside(player.global_position):
		hint = "!! LA GRAVEDAD DEL AGUJERO TE JALA !!\n" + hint
		if not player.holding:
			player.velocity += Espacio.DIR.normalized() * HOLE_PULL * delta

	# En el pulsar, cada vez que pasa el haz te avienta (si estás afuera y suelto).
	if NIVELES[nivel].destino == "pulsar" and not estacion.is_inside(player.global_position):
		hint = "!! CADA PASADA DEL HAZ TE EMPUJA: AGARRATE !!\n" + hint
		if not player.holding:
			player.velocity -= Espacio.DIR.normalized() * espacio.destello * 3.0 * delta

	pista.text = hint
	pista.modulate = Color(1, 0.5, 0.4) if hint.begins_with("!!") else Color.WHITE
	lista.text = _summary(true)
	_update_screen()


## La cosa suelta más cercana a la que estás apuntando (a menos de 2.2 m y unos 12 grados).
func _thing_in_sight() -> RigidBody3D:
	var eye := player.camera.global_position
	var fwd := -player.camera.global_basis.z
	var best: RigidBody3D = null
	for o in objetos:
		if not (is_instance_valid(o) and o is RigidBody3D and o != cargando):
			continue
		var to: Vector3 = o.global_position - eye
		if to.length() < 2.2 and fwd.angle_to(to) < deg_to_rad(12.0) and (best == null or to.length() < best.global_position.distance_to(eye)):
			best = o
	return best


## Pitido cuando avanzas; campanitas cuando terminas una misión.
func _sound_progress(i: int) -> void:
	Sonido.play("exito" if progreso[i] >= _goal(i) else "pitido")


func _pick(body: Object) -> void:
	Sonido.play("recoger")
	cargando = body
	cargando.freeze = true
	cargando.collision_layer = 0
	cargando.collision_mask = 0
	cargando.reparent(player.camera)
	cargando.position = Vector3(0.3, -0.22, -0.55)
	cargando.rotation = Vector3(0.3, 0.5, 0)


func _summary(short: bool) -> String:
	var lv: Dictionary = NIVELES[nivel]
	var done := _done()
	var s := "DIA %d - %s\n" % [nivel + 1, lv.nombre] if short else ""
	for i in 3:
		var mi: Dictionary = lv.misiones[i]
		var count := " %d/%d" % [progreso[i], _goal(i)] if _goal(i) > 1 else ""
		if short:
			s += mi.corto + count + (" [X]" if done[i] else " [ ]") + "\n"
		elif i == 2 and not (done[0] and done[1]):
			s += "[ ] 3. BLOQUEADA: TERMINA 1 Y 2 PRIMERO\n"
		else:
			s += ("[X] " if done[i] else "[ ] ") + "%d. %s%s\n" % [i + 1, mi.texto, count]
	if short and _all_done():
		s += "VE A LA TERMINAL"
	return s


## La pantallita verde del puente muestra lo mismo que la terminal grande.
func _update_screen() -> void:
	for l in get_tree().get_nodes_in_group("terminal_texto"):
		l.text = "ALBA OS v0.3\n%s" % _summary(true)


# ---------------------------------------------------------------- la terminal

func open_terminal() -> void:
	var lv: Dictionary = NIVELES[nivel]
	var s := "ESTACION ALBA :: TERMINAL DE MANDO\n"
	s += "DIA %d :: ORBITA: %s\n" % [nivel + 1, lv.nombre]
	s += "----------------------------------------------\n"
	s += "MISIONES DEL DIA:\n\n" + _summary(false) + "\n"
	s += "----------------------------------------------\n"
	if _all_done() and nivel == NIVELES.size() - 1:
		s += "> SOBREVIVISTE AL PULSAR.\n> FIN DE LA MISION. GRACIAS POR JUGAR.\n\n> ENTER: EMPEZAR DE NUEVO   ESC: CERRAR_"
	elif _all_done():
		s += "> TODO LISTO, ASTRONAUTA.\n> ENTER: VIAJAR A %s   ESC: CERRAR_" % NIVELES[nivel + 1].nombre
	else:
		s += "> CLIC IZQ AGARRA Y USA COSAS.\n> LA TERMINAL ESTA EN EL PUENTE (AL FRENTE, PASANDO EL NODO 2).\n> LA ESCLUSA ESTA EN EL NODO 1.\n\n> ESC: CERRAR_"
	term_text.text = s
	term_text.visible_characters = 0
	typing = 0.0
	Sonido.play("terminal")
	term.visible = true
	get_tree().paused = true


func close_terminal() -> void:
	term.visible = false
	get_tree().paused = false
	was_clicking = true  # que el clic con el que cerraste no cuente como "usar"


func _process(delta: float) -> void:
	if term.visible and viajando <= 0.0:
		var before := int(typing) / 12
		typing += delta * 500.0  # letras por segundo
		if int(typing) / 12 != before and int(typing) < term_text.get_total_character_count():
			Sonido.play("tecla", -6.0)
		term_text.visible_characters = int(typing)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		if term.visible and event is InputEventMouseButton and event.pressed:
			close_terminal()
		return
	if term.visible:
		if event.keycode == KEY_ESCAPE:
			close_terminal()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and _all_done():
			_travel()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_F3:
		# Truco para probar: salta al siguiente nivel.
		progreso = [_goal(0), _goal(1), _goal(2)]
		_travel()


func _travel_screen(delta: float) -> void:
	viajando -= delta
	var next := (nivel + 1) % NIVELES.size()
	term.visible = true
	term_text.visible_characters = -1
	term_text.text = "\n\n\n> MOTORES ENCENDIDOS...\n> VIAJANDO A: %s\n> DIA %d" % [NIVELES[next].nombre, next + 1]
	if viajando <= 0.0:
		term.visible = false
		start_level(next)
		open_terminal()
