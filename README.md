# Juego Espacial · Prototipo de gravedad cero

Estás dentro de una pequeña estación espacial sin gravedad. Si te impulsas, sigues flotando hasta chocar con algo o agarrarte de cualquier superficie. Cada día tienes **3 misiones** en la terminal verde del puente. Si las cumples, la estación viaja al siguiente lugar: **Día 1 Júpiter → Día 2 el Sol → Día 3 el agujero negro**. Puedes salir por la esclusa a flotar afuera, pero si te sueltas y te alejas demasiado, te pierdes en el espacio y regresas al inicio.

**Las misiones del día** (`misiones.gd`):
1. **Ordenar:** agarra con clic izquierdo las cosas que flotan (comida, herramientas o muestras) y llévalas a su cajón.
2. **Una tarea:** encuentra 3 aparatos con luz roja (filtros, escudos o breakers) y úsalos con clic izquierdo.
3. **Reparar afuera:** se desbloquea al terminar las otras dos. Sal por la esclusa, llega a la avería (luz roja que echa chispas) y mantén el clic izquierdo 3 segundos. En el agujero negro, si estás afuera y suelto, la gravedad te jala.

Arriba a la derecha ves cómo vas. Cuando las tres están listas, ve a la terminal y pulsa **Enter** para viajar.

**La estación** (estilo PlayStation 1): tres nodos redondos y doce módulos.
- Nodo 3 (lo nuevo): **PUENTE** (cabina de mando con la terminal de misiones), **TALLER** y **DORMITORIOS** (hacia abajo; se entra por una rendija que se abre al acercarte).
- Nodo 1: **HAB** (donde empiezas; lleva al Nodo 3), **LAB-1** (laboratorio que lleva al Nodo 2), **COCINA** (hacia arriba) y **ESCLUSA** (a la izquierda; la puerta se abre sola al acercarte y da al espacio).
- Nodo 2: **CUPULA** (para ver el cuerpo gigante), **INVERNADERO** (luz rosa y plantas), **ALMACEN**, **GIMNASIO** (hacia abajo) y **COMMS** (hacia arriba).

**Estilo PS1:** el juego se dibuja a 480×270 y se agranda, los vértices lejanos tiemblan un poco, las texturas son pixel art y la pantalla tiene pocos colores con tramado. Todo eso está en `shaders/psx.gdshader` y `shaders/post_ps1.gdshader`.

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
| Usar / agarrar cosas | **Clic izquierdo** (en la terminal, en las cosas sueltas, en los cajones y aparatos). Para reparar, mantenlo |
| Viajar al siguiente lugar | **Enter** en la terminal, con las 3 misiones listas |
| Truco para probar | **F3** salta al siguiente nivel |
| Propulsor de emergencia | **Espacio** (Shift + Espacio para ir hacia atrás). Se recarga al agarrarte |
| Liberar el ratón | Esc (haz clic en la ventana para volver) |

## Archivos

- `main.tscn`: la escena principal: luz, cielo, filtro PS1, estación, jugador y misiones.
- `espacio.gd`: arma lo que hay afuera según el nivel (Júpiter, Sol o agujero negro) y apunta la luz.
- `misiones.gd`: las misiones, los niveles y la terminal verde. En `NIVELES` puedes cambiar qué hay que hacer en cada día y dónde.
- `station.gd`: construye la estación con código. En `_build_station()` cada línea `_module(...)` es un módulo: puedes cambiar su largo, ventanas o agregar más.
- `texturas/`: texturas pixel art de 32×32 (puedes editarlas en cualquier programa de dibujo).
- `shaders/`: el estilo PS1, el cielo con estrellas, Júpiter, el Sol con su corona y el agujero negro (`agujero_negro.gdshader` dobla la luz de verdad, como en Interstellar).
- `player.tscn` / `player.gd`: el astronauta y toda la lógica de gravedad cero.
- `ui/`: los dibujos de la mano y la fuente retro VT323 (licencia libre OFL, en `ui/fuente/OFL.txt`).

Los números del movimiento (largo del brazo, balanceo, propulsor, rebote, distancia para perderte) se pueden cambiar seleccionando el nodo **Jugador** y mirando el panel *Inspector*.
