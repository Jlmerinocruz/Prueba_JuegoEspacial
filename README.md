# Juego Espacial · Prototipo de gravedad cero

Estás dentro de una pequeña estación espacial sin gravedad. Si te impulsas, sigues flotando hasta chocar con algo o agarrarte de cualquier superficie. Por las ventanas se ve un planeta gigante.

**La estación** (estilo PlayStation 1): dos nodos redondos y nueve módulos.
- Nodo 1: **HAB** (dormitorio, donde empiezas), **LAB-1** (laboratorio que lleva al Nodo 2), **COCINA** (hacia arriba) y **ESCLUSA** (cerrada por ahora).
- Nodo 2: **CUPULA** (para ver el planeta), **INVERNADERO** (luz rosa y plantas), **ALMACEN**, **GIMNASIO** (hacia abajo) y **COMMS** (hacia arriba).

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
| Propulsor de emergencia | **Espacio** (Shift + Espacio para ir hacia atrás). Se recarga al agarrarte |
| Liberar el ratón | Esc (haz clic en la ventana para volver) |

## Archivos

- `main.tscn`: la escena principal: sol, planeta, cielo, filtro PS1, estación y jugador.
- `station.gd`: construye la estación con código. En `_build_station()` cada línea `_module(...)` es un módulo: puedes cambiar su largo, ventanas o agregar más.
- `texturas/`: texturas pixel art de 32×32 (puedes editarlas en cualquier programa de dibujo).
- `shaders/`: el estilo PS1, el cielo con estrellas y el planeta.
- `player.tscn` / `player.gd`: el astronauta y toda la lógica de gravedad cero.
- `ui/`: los dibujos de la mano y la fuente retro VT323 (licencia libre OFL, en `ui/fuente/OFL.txt`).

Los números del movimiento (largo del brazo, balanceo, propulsor, rebote) se pueden cambiar seleccionando el nodo **Jugador** y mirando el panel *Inspector*.
