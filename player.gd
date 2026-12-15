extends CharacterBody3D
## Astronauta en gravedad cero.
## No hay gravedad ni fricción: si te mueves, sigues moviéndote hasta chocar o agarrarte.

@export var mouse_sensitivity := 0.003
@export var roll_speed := 1.5          # giro con Q / E (radianes por segundo)
@export var max_push_speed := 6.0      # velocidad máxima al impulsarte desde un asidero
@export var flick_strength := 0.004    # cuánta velocidad da cada píxel/segundo del movimiento rápido del ratón
@export var flick_threshold := 600.0   # qué tan rápido (píxeles/segundo) debe ser el movimiento para impulsarte
@export var grip_stiffness := 25.0     # fuerza del brazo que te sostiene del asidero
@export var grip_damping := 5.0        # qué tan rápido absorbe el brazo tu inercia
@export var thruster_accel := 1.5      # empujón de emergencia (m/s²)
@export var max_fuel := 3.0            # segundos de propulsor
@export var bounce := 0.3              # cuánto rebotas al chocar con una pared (0 = nada, 1 = todo)

var fuel := max_fuel
var holding: Node3D = null             # el asidero que tienes agarrado
var hold_offset := Vector3.ZERO        # dónde estás respecto al asidero
var flick := Vector2.ZERO              # movimiento del ratón mientras te preparas para impulsarte

@onready var camera: Camera3D = $Camera3D
@onready var ray: RayCast3D = $Camera3D/RayCast3D
@onready var hud: Label = $HUD/Info
@onready var crosshair: Label = $HUD/Mira


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _bracing():
		flick += event.relative  # preparado para impulsarte: el ratón empuja en vez de girar
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# En el espacio no hay "arriba": giramos sobre nuestros propios ejes.
		rotate_object_local(Vector3.UP, -event.relative.x * mouse_sensitivity)
		rotate_object_local(Vector3.RIGHT, -event.relative.y * mouse_sensitivity)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var roll := float(Input.is_key_pressed(KEY_Q)) - float(Input.is_key_pressed(KEY_E))
	rotate_object_local(Vector3.FORWARD, roll * roll_speed * delta)
	transform = transform.orthonormalized()  # evita que la rotación se deforme con el tiempo

	var grab_pressed := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	if holding == null and grab_pressed:
		var target := _handhold_in_reach()
		if target:
			holding = target
			hold_offset = (global_position - target.global_position).limit_length(1.0)  # te jalas un poco hacia el asidero
	elif holding != null and not grab_pressed:
		holding = null  # soltarte sin impulso: te quedas con la inercia que traías

	var flick_speed := flick.length() / delta
	if holding and _bracing() and flick_speed > flick_threshold:
		# Arriba = adelante, abajo = atrás, izquierda/derecha = a los lados (según hacia dónde miras).
		var b := camera.global_basis
		var dir := (b.x * flick.x + -b.z * -flick.y).normalized()
		velocity += dir * min(flick_speed * flick_strength, max_push_speed)
		holding = null
	flick = Vector2.ZERO

	if holding:
		# El brazo actúa como un resorte: absorbe tu inercia poco a poco en vez de frenarte en seco.
		var target := holding.global_position + hold_offset
		velocity += ((target - global_position) * grip_stiffness - velocity * grip_damping) * delta
		fuel = max_fuel  # recargas el propulsor mientras estás agarrado
	elif Input.is_key_pressed(KEY_SPACE) and fuel > 0.0:
		var dir := -camera.global_basis.z
		if Input.is_key_pressed(KEY_SHIFT):
			dir = -dir  # frenar / ir hacia atrás
		velocity += dir * thruster_accel * delta
		fuel = max(fuel - delta, 0.0)

	var hit := move_and_collide(velocity * delta)
	if hit:
		velocity = velocity.bounce(hit.get_normal()) * bounce
		# Empujamos un poco las cajas sueltas al chocar con ellas.
		if hit.get_collider() is RigidBody3D:
			hit.get_collider().apply_central_impulse(-hit.get_normal() * 0.5)

	_update_hud()


func _bracing() -> bool:
	return holding != null and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)


func _handhold_in_reach() -> Node3D:
	ray.force_raycast_update()
	var c := ray.get_collider()
	return c if c and c.is_in_group("asidero") else null


func _update_hud() -> void:
	var looking_at := holding == null and _handhold_in_reach() != null
	crosshair.modulate = Color(1, 0.7, 0.1) if (holding or looking_at) else Color(1, 1, 1, 0.6)
	hud.text = "Velocidad: %.1f m/s\nPropulsor: %d%%\n%s" % [
		velocity.length(),
		int(fuel / max_fuel * 100.0),
		("Preparado: mueve el ratón rápido hacia donde quieras ir" if _bracing() else "Agarrado (mantén clic derecho para impulsarte)") if holding else ("Clic para agarrar" if looking_at else "Flotando"),
	]
