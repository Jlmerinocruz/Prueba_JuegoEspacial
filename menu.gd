extends CanvasLayer
## Menú del inicio: eliges a dónde orbita la estación. F2 lo vuelve a abrir.

const FONT := preload("res://ui/fuente/VT323-Regular.ttf")
const OPCIONES := [["jupiter", "1  JUPITER", "UN GIGANTE DE GAS. TU ESTACION ES UN GRANITO."],
		["sol", "2  EL SOL", "TAN CERCA QUE SU LUZ TE CALIENTA EL CASCO."],
		["agujero", "3  AGUJERO NEGRO", "NI LA LUZ ESCAPA. NO TE SUELTES."]]

@onready var espacio := $"../Espacio"
var box: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 16
	box = ColorRect.new()
	box.color = Color(0, 0, 0, 0.85)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.theme = theme
	add_child(box)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(v)
	_label(v, "ESTACION ALBA", 32, Color(0.55, 1, 0.65))
	_label(v, "ELIGE QUE HAY ALLA AFUERA", 16, Color(0.8, 0.8, 0.8))
	v.add_child(Control.new())
	for o in OPCIONES:
		var b := Button.new()
		b.text = o[1]
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", Color(1, 1, 1))
		b.add_theme_color_override("font_hover_color", Color(1, 0.8, 0.2))
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(choose.bind(o[0]))
		v.add_child(b)
		_label(v, "   " + o[2], 12, Color(0.6, 0.6, 0.65))
	v.add_child(Control.new())
	_label(v, "LA ESCLUSA ESTA AL FONDO DEL NODO 1 (A LA IZQUIERDA)", 12, Color(1, 0.4, 0.3))
	open()


func _label(parent: Node, text: String, size: int, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)


func open() -> void:
	box.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func choose(which: String) -> void:
	espacio.build(which)
	box.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	if event.keycode == KEY_F2 and not box.visible:
		open()
	elif box.visible and event.keycode in [KEY_1, KEY_2, KEY_3]:
		choose(OPCIONES[event.keycode - KEY_1][0])
