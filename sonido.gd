extends Node
## Música, ambiente y efectos (se carga solo: está en Proyecto > Autoload como "Sonido").
## Desde cualquier script: Sonido.play("pitido").
## Afuera de la estación no se oye NADA: en el espacio no hay aire que lleve el sonido.
## Los sonidos están en sonidos/ y se generan con herramientas/generar_sonidos.py.

const LOOPS := {  # sonido que se repite: volumen normal en dB
	"musica_titulo": -4.0, "zumbido": -10.0, "ambiente_estacion": -16.0, "propulsor": -12.0, "reparar": -8.0,
	"pulsar_fondo": -9.0,
}

var modo := "titulo"        # "titulo" o "juego"
var afuera := false
var propulsor := false      # el jugador avisa cada momento si está usando el propulsor
var reparando := false      # las misiones avisan si estás manteniendo el clic en algo
var loops := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in LOOPS:
		var p := AudioStreamPlayer.new()
		var st: AudioStreamOggVorbis = load("res://sonidos/%s.ogg" % n).duplicate()
		st.loop = true
		p.stream = st
		p.volume_db = -80.0
		add_child(p)
		p.play()
		loops[n] = p


## radio = true: se oye también afuera, por la radio del traje (más bajito). Solo lo usa el pulsar.
func play(sound: String, volume_db := 0.0, radio := false) -> void:
	if modo == "juego" and afuera:
		if not radio:
			return  # silencio total afuera
		volume_db -= 8.0
	var p := AudioStreamPlayer.new()
	p.stream = load("res://sonidos/%s.ogg" % sound)
	p.volume_db = volume_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("jugador") as Node3D
	var estacion := get_tree().current_scene.get_node_or_null("Estacion") if get_tree().current_scene else null
	if player and estacion:
		afuera = not estacion.is_inside(player.global_position)
	var inside := modo == "juego" and not afuera
	var espacio := get_tree().current_scene.get_node_or_null("Espacio") if get_tree().current_scene else null
	# El pulsar se oye siempre: adentro por las bocinas, afuera por la radio del traje.
	var pulsar: bool = modo == "juego" and espacio != null and espacio.destino == "pulsar"
	var on := {
		"musica_titulo": modo == "titulo",
		"zumbido": inside,
		"ambiente_estacion": inside,
		"propulsor": inside and propulsor and not get_tree().paused,
		"reparar": inside and reparando and not get_tree().paused,
		"pulsar_fondo": pulsar,
	}
	for n in loops:
		var p: AudioStreamPlayer = loops[n]
		# Sube y baja suave (afuera el ruido se corta rápido, como si se cerrara una puerta).
		var target := db_to_linear(LOOPS[n] - (8.0 if afuera else 0.0)) if on[n] else 0.0
		var speed := 6.0 if n in ["propulsor", "reparar"] or (afuera and n != "pulsar_fondo") else 0.6
		p.volume_db = maxf(linear_to_db(move_toward(db_to_linear(p.volume_db), target, delta * speed)), -80.0)
	propulsor = false
	reparando = false
