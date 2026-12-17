extends CharacterBody3D
## Astronauta en gravedad cero.
## No hay gravedad ni fricción: si te mueves, sigues moviéndote hasta chocar o agarrarte.
## Todo con el clic derecho: mantén para agarrarte; mientras estás agarrado, el ratón
## te mueve alrededor del punto agarrado (te jalas con el brazo). Al soltar sales con
## la velocidad que llevabas: un jalón rápido hacia abajo y soltar te lanza hacia arriba.
## Con la rueda del ratón decides qué tan cerca o lejos quedas de tu mano.

@export var mouse_sensitivity := 0.003
@export var roll_speed := 1.5          # giro con A / D (radianes por segundo)
@export var arm_length := 1.4          # distancia inicial a la mano: si te agarras desde más lejos, te jalas hasta aquí
@export var min_reach := 0.5           # lo más cerca que te puedes pegar con la rueda del ratón
@export var max_reach := 2.0           # lo más lejos que puedes estirarte con la rueda del ratón
@export var wheel_step := 0.15         # cuánto cambia la distancia con cada "clic" de la rueda
@export var pull_in_speed := 1.5       # qué tan rápido te jalas hasta el largo del brazo (m/s)
@export_range(0.0, 1.0) var swing_amount := 0.8  # cuánto se mueve tu cuerpo alrededor de la mano al mover el ratón
@export var grip_absorb := 4.0         # qué tan rápido absorbe el brazo tu inercia al agarrarte (más = más brusco)
@export var max_release_speed := 6.0   # velocidad máxima al soltarte después de un jalón
@export var thruster_accel := 4.0      # empujón de emergencia (m/s²)
@export var max_fuel := 4.0            # segundos de propulsor
@export var bounce := 0.3              # cuánto rebotas al chocar con una pared (0 = nada, 1 = todo)
@export var lost_distance := 70.0      # si te alejas más que esto del centro de la estación, te perdiste
@export var station_center := Vector3(0, 0, 2)

var fuel := max_fuel
var holding := false
var grip_point := Vector3.ZERO         # el punto de la nave que tienes agarrado
var hold_target := Vector3.ZERO        # dónde quiere tenerte el brazo
var carry := Vector3.ZERO              # la inercia que traías al agarrarte, que el brazo va absorbiendo
var reach := arm_length                # la distancia a la mano que elegiste con la rueda
var spawn := Transform3D()             # dónde empiezas (para regresar si te pierdes)
var lost_timer := 0.0                  # cuánto falta para regresar al inicio después de perderte

const OPEN_HAND := preload("res://ui/mano_abierta.svg")
const CLOSED_HAND := preload("res://ui/mano_cerrada.svg")

@onready var camera: Camera3D = $Camera3D
@onready var ray: RayCast3D = $Camera3D/RayCast3D
@onready var hud: Label = $HUD/Info
@onready var hand: TextureRect = $HUD/Mano
var linterna: SpotLight3D
const ENERGIA_LINTERNA := 7.0  # fuerte para navegar el apagón, pero con bordes oscuros y parpadeo


## Linterna de mano (tecla F): tenue, de luz amarilla y con el centro irregular, como en las películas de terror.
func _make_flashlight() -> void:
	linterna = SpotLight3D.new()
	linterna.position = Vector3(0.18, -0.15, 0.0)  # la llevas en la mano derecha, no en los ojos
	linterna.light_color = Color(1.0, 0.88, 0.7)
	linterna.light_energy = ENERGIA_LINTERNA
	linterna.spot_range = 20.0
	linterna.spot_attenuation = 0.9
	linterna.spot_angle = 34.0
	linterna.spot_angle_attenuation = 1.2
	linterna.shadow_enabled = true
	linterna.shadow_bias = 0.02
	linterna.light_size = 0.03
	linterna.light_volumetric_fog_energy = 0.25  # el haz se ve en el polvo del aire
	linterna.light_projector = load("res://texturas/linterna.png")
	linterna.visible = false
	camera.add_child(linterna)
	# El derrame: luz débil y ancha alrededor del círculo, como las linternas de verdad.
	# Deja ver por dónde vas sin quitarle lo oscuro a las orillas.
	var derrame := SpotLight3D.new()
	derrame.light_color = linterna.light_color
	derrame.light_energy = 0.7
	derrame.spot_range = 12.0
	derrame.spot_angle = 62.0
	derrame.spot_angle_attenuation = 2.0
	derrame.light_volumetric_fog_energy = 0.0
	linterna.add_child(derrame)


func _ready() -> void:
	add_to_group("jugador")
	_make_flashlight()
	spawn = global_transform
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var before := global_basis
		# En el espacio no hay "arriba": giramos sobre nuestros propios ejes.
		# screen_relative: el movimiento real del ratón, sin importar la resolución baja del juego.
		rotate_object_local(Vector3.UP, -event.screen_relative.x * mouse_sensitivity)
		rotate_object_local(Vector3.RIGHT, -event.screen_relative.y * mouse_sensitivity)
		if holding:
			# Agarrado, giras alrededor de tu mano y no de tu cabeza: el cuerpo se balancea
			# alrededor del punto agarrado (mirar abajo = tu cuerpo sube por encima).
			var offset := hold_target - grip_point
			hold_target = grip_point + offset.lerp((global_basis * before.inverse()) * offset, swing_amount)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Rueda hacia arriba = te jalas hacia la mano; hacia abajo = te alejas.
		var step := -wheel_step if event.button_index == MOUSE_BUTTON_WHEEL_UP else wheel_step
		reach = clampf(reach + step, min_reach, max_reach)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		linterna.visible = not linterna.visible
		Sonido.play("tecla")
	elif event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		$HUD/Ayuda.visible = not $HUD/Ayuda.visible
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if lost_timer > 0.0:
		_lost_screen(delta)
		return
	if not holding and global_position.distance_to(station_center) > lost_distance:
		lost_timer = 4.0  # te fuiste a la deriva
		return
	var roll := float(Input.is_key_pressed(KEY_A)) - float(Input.is_key_pressed(KEY_D))
	rotate_object_local(Vector3.FORWARD, roll * roll_speed * delta)
	transform = transform.orthonormalized()  # evita que la rotación se deforme con el tiempo

	var grab_pressed := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	if not holding and grab_pressed and _surface_in_reach():
		holding = true
		Sonido.play("agarrar")
		grip_point = ray.get_collision_point()
		hold_target = global_position
		carry = velocity
	elif holding and not grab_pressed:
		holding = false  # sigues con la velocidad que traías del último jalón
		velocity = velocity.limit_length(max_release_speed)

	if holding:
		# No frenas en seco: sigues un poco con tu inercia mientras el brazo la absorbe.
		carry *= exp(-grip_absorb * delta)
		var offset := hold_target + carry * delta - grip_point
		# Te vas jalando (o empujando) poco a poco hasta la distancia que elegiste.
		offset = offset.normalized() * maxf(move_toward(offset.length(), reach, pull_in_speed * delta), 0.2)
		hold_target = grip_point + offset
		# El brazo te lleva a donde lo mueves; suavizado para que soltarte después de un jalón se sienta parejo.
		velocity = velocity.lerp(((hold_target - global_position) / delta).limit_length(max_release_speed), 0.5)
		fuel = max_fuel  # recargas el propulsor mientras estás agarrado
	elif Input.is_key_pressed(KEY_SPACE) and fuel > 0.0:
		var dir := -camera.global_basis.z
		if Input.is_key_pressed(KEY_SHIFT):
			dir = -dir  # frenar / ir hacia atrás
		velocity += dir * thruster_accel * delta
		fuel = max(fuel - delta, 0.0)
		Sonido.propulsor = true

	var hit := move_and_collide(velocity * delta)
	if hit and hit.get_collider() is RigidBody3D:
		# Las cosas sueltas pesan poco: salen disparadas y tú casi no frenas.
		var push := -hit.get_normal() * maxf(velocity.dot(-hit.get_normal()), 0.0)
		hit.get_collider().linear_velocity += push * 1.3
		velocity -= push * 0.15
		hit = move_and_collide(hit.get_remainder())
	if hit and not hit.get_collider() is RigidBody3D:
		if velocity.length() > 1.5:
			Sonido.play("choque", linear_to_db(clampf(velocity.length() / 5.0, 0.2, 1.0)))
		velocity = velocity.bounce(hit.get_normal()) * bounce

	# La linterna es vieja: tiembla poquito con tu mano y de vez en cuando parpadea.
	if linterna.visible:
		var t := Time.get_ticks_msec() / 1000.0
		linterna.rotation = Vector3(sin(t * 1.3) * 0.01, sin(t * 0.9) * 0.012, 0.0)
		linterna.light_energy = 0.15 if fmod(t, 9.7) > 9.5 and fmod(t * 17.0, 1.0) > 0.5 else ENERGIA_LINTERNA

	_update_hud()


## Pantalla de "te perdiste": se oscurece, muestra el mensaje y te regresa al inicio.
func _lost_screen(delta: float) -> void:
	lost_timer -= delta
	var panel: ColorRect = $HUD/Perdido
	panel.visible = lost_timer > 0.0
	panel.modulate.a = clampf((4.0 - lost_timer) * 1.5, 0.0, 1.0) * clampf(lost_timer * 2.0, 0.0, 1.0)
	move_and_collide(velocity * delta)  # mientras tanto sigues flotando lejos
	if lost_timer <= 0.0:
		global_transform = spawn
		velocity = Vector3.ZERO
		holding = false
		fuel = max_fuel
		panel.visible = false


func _surface_in_reach() -> bool:
	ray.force_raycast_update()
	var c := ray.get_collider()
	return c != null and not c is RigidBody3D  # cualquier parte de la nave sirve; las cajas sueltas no


func _update_hud() -> void:
	var center := get_viewport().get_visible_rect().size / 2.0
	var hand_at := center
	if holding:
		hand.texture = CLOSED_HAND
		hand.modulate.a = 1.0
		if not camera.is_position_behind(grip_point):
			hand_at = camera.unproject_position(grip_point)  # la mano se queda en el punto agarrado
	else:
		hand.texture = OPEN_HAND
		hand.modulate.a = 1.0 if _surface_in_reach() else 0.25  # transparente: no hay nada a tu alcance
	hand.position = hand_at - hand.size / 2.0

	hud.text = "VEL %.1f m/s\nPROP %d%%\nBRAZO %.1f m" % [velocity.length(), int(fuel / max_fuel * 100.0), reach]
