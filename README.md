# Juego Espacial · Prototipo de gravedad cero

Estás dentro de una pequeña estación espacial sin gravedad. Si te impulsas, sigues flotando hasta chocar con algo o agarrarte de cualquier superficie. Cada día tienes **3 misiones** en la terminal verde del puente. Si las cumples, la estación viaja al siguiente lugar: **Día 1 Júpiter → Día 2 el Sol → Día 3 el agujero negro**. Puedes salir por la esclusa a flotar afuera, pero si te sueltas y te alejas demasiado, te pierdes en el espacio y regresas al inicio.

**Las misiones del día** (`misiones.gd`) cambian cada día. La tercera siempre es afuera y se desbloquea al terminar las otras dos:
- **Día 1, Júpiter:** guardar la comida que flota en la cocina, cambiar 3 filtros de aire y reparar el panel solar.
- **Día 2, el Sol:** 8 segundos de bici en el gimnasio, tomar 3 fotos del Sol desde las ventanas y limpiar 3 paneles solares quemados.
- **Día 3, agujero negro:** encontrar las 3 fotos perdidas de Ibarra, reiniciar 3 breakers y reparar la luz de la punta de la viga. Si estás afuera y suelto, la gravedad del agujero te jala.

Todo se hace con el **clic izquierdo**: agarras cosas y las llevas a su cajón (rayas amarillas), o usas aparatos (algunos piden mantener el clic).

Arriba a la derecha ves cómo vas. Cuando las tres están listas, ve a la terminal y pulsa **Enter** para viajar.

**La estación** (estilo PlayStation 1): tres nodos redondos y doce módulos.
- Nodo 3 (lo nuevo): **PUENTE** (cabina de mando con la terminal de misiones), **TALLER** y **DORMITORIOS** (hacia abajo; se entra por una rendija que se abre al acercarte).
- Nodo 1: **HAB** (donde empiezas; lleva al Nodo 3), **LAB-1** (laboratorio que lleva al Nodo 2), **COCINA** (hacia arriba) y **ESCLUSA** (a la izquierda; la puerta se abre sola al acercarte y da al espacio).
- Nodo 2: **CUPULA** (para ver el cuerpo gigante), **INVERNADERO** (luz rosa y plantas), **ALMACEN**, **GIMNASIO** (hacia abajo) y **COMMS** (hacia arriba).

**Gráficos realistas:** resolución completa, materiales con relieve, rugosidad y metal (texturas de 1024 px hechas con `herramientas/generar_texturas.py`), sombras suaves, luz que rebota en las paredes (SDFGI + SSIL), reflejos, polvo en el aire que deja ver los rayos de luz de las ventanas y exposición automática (como el ojo: adentro se ajusta a la luz de las lámparas, afuera al Sol). La luz del planeta y del Sol entra de verdad por las ventanas: si se va la luz (**F5**), solo queda esa.

**Título y sonido:** al abrir el juego ves la estación flotando frente al planeta de tu partida, con música lenta. **Juego nuevo** empieza en el Día 1 y **Continuar partida** sigue en el día donde te quedaste (se guarda solo al empezar cada día). Dentro de la estación hay un zumbido eléctrico y un fondo oscuro muy bajo; afuera no se oye **nada**. La música y los efectos (`sonidos/`) están hechos con código en `herramientas/generar_sonidos.py`: si cambias algo ahí, córrelo con Python para volver a crearlos. `sonido.gd` decide qué suena y cuándo.

## Cómo abrirlo

1. Descarga **Godot 4.7** (versión *Standard*, no la .NET) desde https://godotengine.org/download
2. Descarga este proyecto (botón verde **Code → Download ZIP** en GitHub) y descomprímelo.
3. Abre Godot, pulsa **Importar**, elige el archivo `project.godot` de esta carpeta y pulsa **Importar y editar**.
4. Pulsa **Play** (▶, arriba a la derecha) o la tecla **F5**.

## Controles

| Acción | Tecla |
|---|---|
| Mirar | Ratón |
| Girar sobre ti mismo | Q / E |
| Agarrarte | Mantén **clic derecho** cuando la mano abierta se vea clara (cualquier pared, techo, piso o barra cercana). La mano se cierra, no frenas en seco y te vas jalando hasta tener el brazo a su largo normal |
| Jalarte / impulsarte | Sin soltar el clic, mueve el ratón: tu cuerpo se mueve alrededor de la mano. Haz un jalón rápido y suelta para salir volando con esa velocidad (jalón hacia abajo = sales hacia arriba) |
| Soltarte | Suelta el clic derecho. Si estabas quieto, te quedas flotando |
| Acercarte / alejarte de tu mano | **Rueda del ratón** mientras estás agarrado (arriba = más cerca, abajo = más lejos) |
| Mostrar / ocultar la ayuda | F1 |
| Pantalla completa / ventana | F11 (el juego ya empieza en pantalla completa) |
| Usar / agarrar cosas | **Clic izquierdo** (en la terminal, en las cosas sueltas, en los cajones y aparatos). Para reparar, mantenlo |
| Viajar al siguiente lugar | **Enter** en la terminal, con las 3 misiones listas |
| Truco para probar | **F3** salta al siguiente nivel |
| Apagón (para probar) | **F5** se va / regresa la luz de la estación |
| Calidad alta / ligera | **F6** (si el juego va lento en tu compu) |
| Propulsor de emergencia | **Espacio** (Shift + Espacio para ir hacia atrás). Se recarga al agarrarte |
| Liberar el ratón | Esc (haz clic en la ventana para volver) |

## Archivos

- `main.tscn`: la escena principal: luz del Sol, luz que rebota del planeta, cielo, estación, jugador y misiones.
- `espacio.gd`: arma lo que hay afuera según el nivel (Júpiter, Sol o agujero negro) y apunta la luz.
- `misiones.gd`: las misiones, los niveles y la terminal verde. En `NIVELES` puedes cambiar qué hay que hacer en cada día y dónde.
- `station.gd`: construye la estación con código. En `_build_station()` cada línea `_module(...)` es un módulo: puedes cambiar su largo, ventanas o agregar más.
- `texturas/`: por cada material, `_color`, `_normal` (relieve) y `_orm` (sombra en huecos, rugosidad, metal). Se generan con `python3 herramientas/generar_texturas.py`.
- `shaders/`: el cielo con estrellas, la atmósfera de Júpiter, Júpiter, el Sol con su corona y el agujero negro (`agujero_negro.gdshader` dobla la luz de verdad, como en Interstellar).
- `player.tscn` / `player.gd`: el astronauta y toda la lógica de gravedad cero.
- `ui/`: los dibujos de la mano y la fuente retro VT323 (licencia libre OFL, en `ui/fuente/OFL.txt`).

Los números del movimiento (largo del brazo, balanceo, propulsor, rebote, distancia para perderte) se pueden cambiar seleccionando el nodo **Jugador** y mirando el panel *Inspector*.
