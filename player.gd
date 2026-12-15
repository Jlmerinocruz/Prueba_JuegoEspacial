extends CharacterBody3D
## Astronauta en gravedad cero.
## No hay gravedad ni fricción: si te mueves, sigues moviéndote hasta chocar o agarrarte.

@export var mouse_sensitivity := 0.003
@export var roll_speed := 1.5          # giro con Q / E (radianes por segundo)
@export var push_speed := 4.0          # velocidad al impulsarte desde un asidero
@export var thruster_accel := 1.5      # empujón de emergencia (m/s²)
@export var max_fuel := 3.0            # segundos de propulsor
@export var bounce := 0.3              # cuánto rebotas al chocar con una pared (0 = nada, 1 = todo)

var fuel := max_fuel
var holding: Node3D = null             # el asidero que tienes agarrado
var hold_offset := Vector3.ZERO        # dónde estás respecto al asidero

@onready var camera: Camera3D = $Camera3D
@onready var ray: RayCast3D = $Camera3D/RayCast3D
@onready var hud: Label = $HUD/Info
@onready var crosshair: Label = $HUD/Mira


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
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
			hold_offset = global_position - target.global_position
	elif holding != null and not grab_pressed:
		holding = null
		# Soltar = empujarte hacia donde miras. Clic derecho al soltar = soltarte suave.
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			velocity = -camera.global_basis.z * push_speed

	if holding:
		velocity = Vector3.ZERO
		global_position = holding.global_position + hold_offset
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
		"Agarrado" if holding else ("Clic para agarrar" if looking_at else "Flotando"),
	]
