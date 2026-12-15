extends CanvasLayer
## Las misiones del día y los niveles.
##
## Cada nivel es un lugar (Júpiter, el Sol, el agujero negro) con 3 misiones:
##   1. ordenar: agarra cosas sueltas (clic izquierdo) y guárdalas en su cajón,
##   2. una tarea: encuentra 3 aparatos y úsalos,
##   3. reparar algo AFUERA de la estación (siempre la última: se abre al terminar las otras dos).
## Cuando las tres están listas, vas a la terminal del puente y viajas al siguiente nivel.
##
## Para cambiar o agregar niveles, edita NIVELES. Las posiciones son metros dentro de
## cada módulo: x/y van de -1 a 1 (el centro del pasillo es 0) y z es qué tan adentro.

const Espacio := preload("res://espacio.gd")
const Estacion := preload("res://station.gd")
const Jugador := preload("res://player.gd")
const FONT := preload("res://ui/fuente/VT323-Regular.ttf")
const VERDE := Color(0.35, 1.0, 0.45)
const ROJO := Color(1.0, 0.35, 0.3)
const REPAIR_TIME := 3.0   # segundos manteniendo el clic para reparar
const HOLE_PULL := 0.35    # qué tan fuerte te jala el agujero negro cuando estás afuera (m/s²)

const NIVELES := [
	{
		"destino": "jupiter", "nombre": "JUPITER",
		"ordenar": {"texto": "GUARDA LA COMIDA QUE FLOTA EN LA COCINA", "cosa": "comida", "modulo": "COCINA",
			"cajon": ["ALMACEN", Vector3(0, -0.95, 1.4)], "cajon_texto": "COMIDA"},
		"tarea": {"texto": "CAMBIA LOS FILTROS DE AIRE", "aparato": "FILTRO",
			"lugares": [["LAB-1", Vector3(0, -1.08, 4.0)], ["GIMNASIO", Vector3(0, 1.08, 3.2)], ["DORMITORIOS", Vector3(0, -1.08, 3.5)]]},
		"reparar": {"texto": "REPARA EL PANEL SOLAR (AFUERA, EN LA VIGA)", "pos": Vector3(8.3, 0.5, 0.0)},
	},
	{
		"destino": "sol", "nombre": "EL SOL",
		"ordenar": {"texto": "JUNTA LAS HERRAMIENTAS SUELTAS DEL LAB", "cosa": "herramienta", "modulo": "LAB-1",
			"cajon": ["TALLER", Vector3(0, -0.95, 3.4)], "cajon_texto": "HERRAMIENTAS"},
		"tarea": {"texto": "BAJA LOS ESCUDOS TERMICOS", "aparato": "ESCUDO",
			"lugares": [["COCINA", Vector3(0, -1.08, 3.2)], ["HAB", Vector3(0, 1.08, 3.0)], ["PUENTE", Vector3(0, 1.08, 3.0)]]},
		"reparar": {"texto": "REPARA LA ANTENA (AFUERA, ARRIBA DE COMMS)", "pos": Vector3(0.7, 5.8, 11.6)},
	},
	{
		"destino": "agujero", "nombre": "AGUJERO NEGRO",
		"ordenar": {"texto": "GUARDA LAS MUESTRAS DEL INVERNADERO", "cosa": "muestra", "modulo": "INVERNADERO",
			"cajon": ["LAB-1", Vector3(0, -0.95, 6.8)], "cajon_texto": "MUESTRAS"},
		"tarea": {"texto": "REINICIA LOS 3 BREAKERS DE EMERGENCIA", "aparato": "BREAKER",
			"lugares": [["ALMACEN", Vector3(0, 1.08, 4.4)], ["COMMS", Vector3(0, -1.08, 2.8)], ["TALLER", Vector3(0, 1.08, 1.5)]]},
		"reparar": {"texto": "REPARA LA LUZ DE LA PUNTA DE LA VIGA. NO TE SUELTES", "pos": Vector3(16.2, 0.5, 0.0)},
	},
]

@onready var estacion: Estacion = $"../Estacion"
@onready var espacio: Node3D = $"../Espacio"
@onready var player: Jugador = $"../Jugador"

var nivel := 0
var guardadas := 0          # cuántas cosas ya guardaste
var total_cosas := 4
var usados := 0             # cuántos aparatos de la tarea ya usaste
var reparado := 0.0         # avance de la reparación (0 a REPAIR_TIME)
var cargando: Node3D = null # la cosa que traes en la mano
var objetos: Array[Node] = []
var repair_light: OmniLight3D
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
	start_level(0)
	open_terminal()


func _label(theme: Theme, size: int, color: Color) -> Label:
	var l := Label.new()
	l.theme = theme
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	add_child(l)
	return l


# ---------------------------------------------------------------- niveles

func start_level(n: int) -> void:
	nivel = n
	guardadas = 0
	usados = 0
	reparado = 0.0
	for o in objetos:
		if is_instance_valid(o):
			o.queue_free()
	objetos.clear()
	cargando = null
	var lv: Dictionary = NIVELES[nivel]
	espacio.build(lv.destino)
	_spawn_things(lv.ordenar)
	for l in lv.tarea.lugares:
		_spawn_device(l[0], l[1], lv.tarea.aparato)
	_spawn_repair(lv.reparar.pos)
	player.global_transform = player.spawn
	player.velocity = Vector3.ZERO
	player.holding = false


func _done() -> Array: return [guardadas >= total_cosas, usados >= 3, reparado >= REPAIR_TIME]


func _all_done() -> bool:
	return not _done().has(false)


func _travel() -> void:
	close_terminal()
	viajando = 3.0


# ---------------------------------------------------------------- cosas de las misiones

func _module(mod_name: String) -> Node3D:
	return estacion.get_node("Detalles/" + mod_name)


func _spawn_things(o: Dictionary) -> void:
	var mod := _module(o.modulo)
	var length: float = mod.get_meta("largo")
	var rng := RandomNumberGenerator.new()
	rng.seed = nivel
	for i in total_cosas:
		var pos := mod.global_transform * Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.4, 0.4), 1.0 + (length - 1.8) * i / float(total_cosas - 1))
		var b := estacion._rigid(pos, Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.6, 0.5, Vector3(0.25, 0.25, 0.25))
		match o.cosa:
			"comida":
				estacion._box(b, Vector3(0.18, 0.24, 0.08), Vector3.ZERO, Vector3.ZERO, estacion.m.food_a if i % 2 else estacion.m.food_b)
			"herramienta":
				estacion._box(b, Vector3(0.05, 0.05, 0.3), Vector3.ZERO, Vector3.ZERO, estacion.m.metal)
				estacion._box(b, Vector3(0.07, 0.07, 0.12), Vector3(0, 0, -0.12), Vector3.ZERO, estacion.m.red if i % 2 else estacion.m.rail)
			"muestra":
				estacion._cyl(b, 0.05, 0.22, Vector3.ZERO, Vector3.ZERO, estacion.m.glass_tube)
				estacion._sphere(b, 0.04, Vector3.ZERO, estacion.m.leaf)
		b.set_meta("cosa", true)
		objetos.append(b)
	# El cajón donde se guardan.
	var c := estacion._box(_module(o.cajon[0]), Vector3(0.7, 0.4, 0.6), o.cajon[1], Vector3.ZERO, estacion.m.stripes, true)
	estacion._box(c, Vector3(0.6, 0.02, 0.5), Vector3(0, 0.2, 0), Vector3.ZERO, estacion.m.dark)
	estacion._sign(c, "CAJON\n" + o.cajon_texto, Vector3(0, 0.23, 0), Vector3(-PI / 2, 0, 0), 20, Color(0.1, 0.1, 0.1))
	c.get_child(0).set_meta("cajon", true)
	objetos.append(c)


func _spawn_device(module: String, pos: Vector3, label: String) -> void:
	var d := estacion._box(_module(module), Vector3(0.4, 0.2, 0.3), pos, Vector3.ZERO, estacion.m.dark, true)
	var s := -signf(pos.y)  # hacia dónde queda el pasillo (está en el piso o en el techo)
	var bulb := estacion._box(d, Vector3(0.12, 0.06, 0.12), Vector3(0, 0.1 * s, -0.07), Vector3.ZERO, estacion.m.red_light)
	var l := estacion._light(d, Vector3(0, 0.3 * s, 0), Color(1, 0.15, 0.1), 0.5, 2.0)
	estacion._sign(d, label, Vector3(0, 0.105 * s, 0.07), Vector3(-PI / 2 * s, 0, 0), 16, Color(0.9, 0.9, 0.9))
	d.get_child(0).set_meta("aparato", [bulb, l])
	objetos.append(d)


func _spawn_repair(pos: Vector3) -> void:
	var r := estacion._box(estacion, Vector3(0.6, 0.35, 0.6), pos, Vector3(0.2, 0.4, 0), estacion.m.panel, true)
	estacion._box(r, Vector3(0.4, 0.05, 0.4), Vector3(0, 0.19, 0), Vector3.ZERO, estacion.m.vent)
	estacion._sign(r, "AVERIA", Vector3(0, 0.22, 0), Vector3(-PI / 2, 0, 0), 32, Color(0.9, 0.1, 0.05))
	repair_light = OmniLight3D.new()
	repair_light.position = Vector3(0, 0.6, 0)
	repair_light.light_color = Color(1, 0.3, 0.1)
	repair_light.omni_range = 5.0
	repair_light.light_cull_mask = 2
	r.add_child(repair_light)
	for v in r.find_children("*", "VisualInstance3D", true, false):
		v.layers = 2  # está afuera: la ilumina la luz del espacio
	r.layers = 2
	r.get_child(0).set_meta("reparar", true)
	objetos.append(r)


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
			guardadas += 1
	elif hit and hit.has_meta("aparato"):
		hint = "CLIC IZQ: " + ("BAJAR" if nivel == 1 else "CAMBIAR" if nivel == 0 else "REINICIAR")
		if click:
			var parts: Array = hit.get_meta("aparato")
			parts[0].material_override = estacion.m.green_light
			parts[1].light_color = Color(0.2, 1.0, 0.3)
			hit.remove_meta("aparato")
			usados += 1
	elif hit and hit.has_meta("reparar") and not done[2]:
		if not (done[0] and done[1]):
			hint = "PRIMERO TERMINA LAS MISIONES 1 Y 2"
		else:
			hint = "MANTEN CLIC IZQ: REPARANDO %d%%" % int(reparado / REPAIR_TIME * 100.0)
			if clicking:
				reparado = minf(reparado + delta, REPAIR_TIME)
	elif cargando:
		hint = "LLEVALO AL CAJON EN %s (RAYAS AMARILLAS)" % NIVELES[nivel].ordenar.cajon[0]

	# La avería echa chispas (parpadea) hasta que la arreglas.
	if repair_light:
		if done[2]:
			repair_light.light_color = Color(0.2, 1.0, 0.3)
			repair_light.light_energy = 0.8
		else:
			repair_light.light_energy = 2.0 if fmod(t * 7.0, 1.0) < 0.3 and fmod(t, 1.3) < 0.7 else 0.2

	# En el agujero negro, si estás afuera y suelto, te va jalando.
	var lv: Dictionary = NIVELES[nivel]
	if lv.destino == "agujero" and not estacion.is_inside(player.global_position):
		hint = "!! LA GRAVEDAD DEL AGUJERO TE JALA !!\n" + hint
		if not player.holding:
			player.velocity += Espacio.DIR.normalized() * HOLE_PULL * delta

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


func _pick(body: Object) -> void:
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
	var lines := [
		"%s (%d/%d)" % [lv.ordenar.texto, guardadas, total_cosas],
		"%s (%d/3)" % [lv.tarea.texto, usados],
		lv.reparar.texto if done[0] and done[1] or done[2] else "BLOQUEADA: TERMINA 1 Y 2 PRIMERO",
	]
	var names := ["ORDENAR %d/%d" % [guardadas, total_cosas], "%s %d/3" % [lv.tarea.aparato, usados], "REPARAR AFUERA"]
	var s := "DIA %d - %s\n" % [nivel + 1, lv.nombre] if short else ""
	for i in 3:
		if short:
			s += names[i] + (" [X]" if done[i] else " [ ]") + "\n"
		else:
			s += ("[X] " if done[i] else "[ ] ") + "%d. %s\n" % [i + 1, lines[i]]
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
		s += "> SOBREVIVISTE AL AGUJERO NEGRO.\n> FIN DEL TURNO. GRACIAS POR JUGAR.\n\n> ENTER: EMPEZAR DE NUEVO   ESC: CERRAR_"
	elif _all_done():
		s += "> TODO LISTO, ASTRONAUTA.\n> ENTER: VIAJAR A %s   ESC: CERRAR_" % NIVELES[nivel + 1].nombre
	else:
		s += "> CLIC IZQ AGARRA Y USA COSAS.\n> LA TERMINAL ESTA EN EL PUENTE (NODO 3, AL FRENTE).\n> LA ESCLUSA ESTA EN EL NODO 1.\n\n> ESC: CERRAR_"
	term_text.text = s
	term_text.visible_characters = 0
	typing = 0.0
	term.visible = true
	get_tree().paused = true


func close_terminal() -> void:
	term.visible = false
	get_tree().paused = false
	was_clicking = true  # que el clic con el que cerraste no cuente como "usar"


func _process(delta: float) -> void:
	if term.visible and viajando <= 0.0:
		typing += delta * 500.0  # letras por segundo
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
		guardadas = total_cosas
		usados = 3
		reparado = REPAIR_TIME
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
