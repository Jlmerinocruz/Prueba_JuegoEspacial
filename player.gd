extends CharacterBody3D
## Astronauta en gravedad cero.
## No hay gravedad ni fricción: si te mueves, sigues moviéndote hasta chocar o agarrarte.
## Todo se hace con el clic derecho: mantener = agarrarte, jalar el ratón y soltar = impulsarte.

@export var mouse_sensitivity := 0.003
@export var roll_speed := 1.5          # giro con Q / E (radianes por segundo)
@export var push_speed := 5.0          # velocidad al impulsarte
@export var drag_for_90 := 150.0       # píxeles que hay que jalar el ratón para salir a 90° de donde miras
@export var min_drag := 10.0           # si jalas menos que esto, solo te sueltas sin impulso
@export var grip_stiffness := 25.0     # fuerza del brazo que te sostiene
@export var grip_damping := 5.0        # qué tan rápido absorbe el brazo tu inercia
@export var thruster_accel := 1.5      # empujón de emergencia (m/s²)
@export var max_fuel := 3.0            # segundos de propulsor
@export var bounce := 0.3              # cuánto rebotas al chocar con una pared (0 = nada, 1 = todo)

var fuel := max_fuel
var holding := false
var hold_target := Vector3.ZERO        # el punto donde te sostiene el brazo
var drag := Vector2.ZERO               # cuánto has jalado el ratón mientras estás agarrado

@onready var camera: Camera3D = $Camera3D
@onready var ray: RayCast3D = $Camera3D/RayCast3D
@onready var hud: Label = $HUD/Info
@onready var crosshair: Label = $HUD/Mira
@onready var aim: Label = $HUD/Destino


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and holding:
		drag += event.relative  # agarrado: el ratón apunta el impulso en vez de girar la vista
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

	var grab_pressed := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	if not holding and grab_pressed and _surface_in_reach():
		holding = true
		drag = Vector2.ZERO
		# Te sostienes a un brazo de distancia del punto que tocaste.
		hold_target = ray.get_collision_point() + (global_position - ray.get_collision_point()).limit_length(1.0)
	elif holding and not grab_pressed:
		holding = false
		if drag.length() >= min_drag:
			velocity += _launch_direction() * push_speed
		# Si casi no jalaste, solo te sueltas y sigues con la inercia que traías.

	if holding:
		# El brazo actúa como un resorte: absorbe tu inercia poco a poco en vez de frenarte en seco.
		velocity += ((hold_target - global_position) * grip_stiffness - velocity * grip_damping) * delta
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


## Como una resortera: sales al lado contrario de donde jalas el ratón.
## Jalar poquito = casi hacia donde miras; jalar abajo 150 px = hacia arriba; jalar más = hacia atrás.
func _launch_direction() -> Vector3:
	var side := Vector3(-drag.x, drag.y, 0.0).normalized()  # en pantalla la Y crece hacia abajo
	var angle := minf(drag.length() / drag_for_90 * PI / 2.0, PI)
	return camera.global_basis * (Vector3.FORWARD * cos(angle) + side * sin(angle))


func _surface_in_reach() -> bool:
	ray.force_raycast_update()
	var c := ray.get_collider()
	return c != null and not c is RigidBody3D  # cualquier parte de la nave sirve; las cajas sueltas no


func _update_hud() -> void:
	var can_grab := not holding and _surface_in_reach()
	crosshair.modulate = Color(1, 0.7, 0.1) if (holding or can_grab) else Color(1, 1, 1, 0.6)

	var aiming := holding and drag.length() >= min_drag
	aim.visible = aiming
	var status := "Flotando"
	if aiming:
		var dir := _launch_direction()
		var center := get_viewport().get_visible_rect().size / 2.0
		if dir.dot(-camera.global_basis.z) > 0.2:
			aim.position = camera.unproject_position(global_position + dir * 5.0) - aim.size / 2.0
		else:
			# Fuera de la vista: dejamos el círculo en la orilla de la pantalla, del lado hacia donde saldrás.
			aim.position = center - drag.normalized() * center.y * 0.9 - aim.size / 2.0
		status = "Suelta para salir hacia atrás" if dir.dot(-camera.global_basis.z) < -0.2 else "Suelta para salir hacia el círculo"
	elif holding:
		status = "Agarrado: jala el ratón al lado contrario de donde quieres ir"
	elif can_grab:
		status = "Clic derecho para agarrarte"

	hud.text = "Velocidad: %.1f m/s\nPropulsor: %d%%\n%s" % [velocity.length(), int(fuel / max_fuel * 100.0), status]
