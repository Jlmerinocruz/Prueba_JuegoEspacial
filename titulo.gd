extends CanvasLayer
## Pantalla de título: la estación flotando frente al planeta, con Juego nuevo / Continuar / Salir.
## La partida se guarda sola al empezar cada día (en user://partida.cfg).

const FONT := preload("res://ui/fuente/VT323-Regular.ttf")
const Espacio := preload("res://espacio.gd")
const SAVE := "user://partida.cfg"

@onready var misiones := $"../Misiones"
@onready var player := $"../Jugador"
var cam: Camera3D
var box: Control
var continuar: Button
var t := 0.0


static func saved_day() -> int:
	var cfg := ConfigFile.new()
	return cfg.get_value("partida", "dia", -1) if cfg.load(SAVE) == OK else -1


static func save_day(day: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("partida", "dia", day)
	cfg.save(SAVE)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 6
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 60000.0
	get_parent().add_child.call_deferred(cam)
	var theme := Theme.new()
	theme.default_font = FONT
	box = Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.theme = theme
	add_child(box)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	v.offset_left = 28
	v.offset_top = -150
	v.offset_bottom = -20
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.add_child(v)
	_label(v, "ESTACION ALBA", 40, Color(0.85, 0.9, 1.0))
	_label(v, "UN TURNO A SOLAS EN EL ESPACIO", 14, Color(0.6, 0.65, 0.7))
	v.add_child(Control.new())
	var nuevo := _button(v, "JUEGO NUEVO", _new_game)
	continuar = _button(v, "CONTINUAR PARTIDA", _continue)
	_button(v, "SALIR", func(): get_tree().quit())
	open()
	nuevo.grab_focus.call_deferred()


func _label(parent: Node, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color.BLACK)
	parent.add_child(l)


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
	b.add_theme_color_override("font_hover_color", Color(0.4, 1.0, 0.5))
	b.add_theme_color_override("font_focus_color", Color(0.4, 1.0, 0.5))
	b.add_theme_color_override("font_disabled_color", Color(0.3, 0.3, 0.33))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func():
		Sonido.play("menu_ok")
		action.call())
	b.focus_entered.connect(Sonido.play.bind("menu_mover"))
	b.mouse_entered.connect(b.grab_focus)
	parent.add_child(b)
	return b


func open() -> void:
	var day := saved_day()
	continuar.disabled = day < 0
	continuar.text = "CONTINUAR PARTIDA" + ("  (DIA %d)" % (day + 1) if day >= 0 else "")
	misiones.start_level(maxi(day, 0), false)  # de fondo se ve el planeta de tu partida
	misiones.visible = false
	player.get_node("HUD").visible = false
	box.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sonido.modo = "titulo"
	cam.make_current.call_deferred()


func _start(day: int) -> void:
	box.visible = false
	misiones.visible = true
	player.get_node("HUD").visible = true
	player.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sonido.modo = "juego"
	misiones.start_level(day)
	misiones.open_terminal()


func _new_game() -> void:
	_start(0)


func _continue() -> void:
	_start(saved_day())


func _process(delta: float) -> void:
	if not box.visible or not cam.is_inside_tree():
		return
	# La cámara da vueltas muy despacio: la estación es un puntito frente al planeta.
	t += delta
	var d := Espacio.DIR.normalized()
	var side := d.cross(Vector3.UP).normalized()
	# Miramos un poco "por encima" del planeta: se ve su borde, el espacio negro y la estación chiquita.
	var tilt := -40.0 if misiones.NIVELES[misiones.nivel].destino == "agujero" else -62.0
	var look := d.rotated(side, deg_to_rad(tilt)).rotated(d, 0.15 * sin(t * 0.03))
	var center := Vector3(4, 0, 2)
	var pos := center - look * (115.0 + 8.0 * sin(t * 0.05))
	cam.global_transform = Transform3D(Basis.looking_at(look, d.cross(side)).rotated(look, 0.1), pos)
	cam.global_transform.origin = pos
	# Corremos la vista para que la estación quede a la derecha y el menú a la izquierda.
	cam.h_offset = -16.0
	cam.v_offset = 4.0
