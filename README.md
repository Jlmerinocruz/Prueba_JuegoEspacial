# Juego Espacial · Prototipo de gravedad cero

Estás dentro de una pequeña estación espacial sin gravedad. Si te impulsas, sigues flotando hasta chocar con algo o agarrarte de cualquier superficie. Al empezar eliges qué hay afuera: **Júpiter**, **el Sol** o **un agujero negro**, enormes junto a la estación. Puedes salir por la esclusa a flotar afuera, pero si te sueltas y te alejas demasiado, te pierdes en el espacio y regresas al inicio.

**La estación** (estilo PlayStation 1): dos nodos redondos y nueve módulos.
- Nodo 1: **HAB** (dormitorio, donde empiezas), **LAB-1** (laboratorio que lleva al Nodo 2), **COCINA** (hacia arriba) y **ESCLUSA** (a la izquierda; la puerta se abre sola al acercarte y da al espacio).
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
| Elegir destino | **1** Júpiter, **2** el Sol, **3** agujero negro (en el menú) |
| Volver al menú de destinos | F2 |
| Propulsor de emergencia | **Espacio** (Shift + Espacio para ir hacia atrás). Se recarga al agarrarte |
| Liberar el ratón | Esc (haz clic en la ventana para volver) |

## Archivos

- `main.tscn`: la escena principal: luz, cielo, filtro PS1, estación, jugador y menú.
- `espacio.gd`: arma lo que hay afuera según el destino (Júpiter, Sol o agujero negro) y apunta la luz.
- `menu.gd`: el menú para elegir destino (F2 lo vuelve a abrir).
- `station.gd`: construye la estación con código. En `_build_station()` cada línea `_module(...)` es un módulo: puedes cambiar su largo, ventanas o agregar más.
- `texturas/`: texturas pixel art de 32×32 (puedes editarlas en cualquier programa de dibujo).
- `shaders/`: el estilo PS1, el cielo con estrellas, Júpiter, el Sol con su corona y el agujero negro (`agujero_negro.gdshader` dobla la luz de verdad, como en Interstellar).
- `player.tscn` / `player.gd`: el astronauta y toda la lógica de gravedad cero.
- `ui/`: los dibujos de la mano y la fuente retro VT323 (licencia libre OFL, en `ui/fuente/OFL.txt`).

Los números del movimiento (largo del brazo, balanceo, propulsor, rebote, distancia para perderte) se pueden cambiar seleccionando el nodo **Jugador** y mirando el panel *Inspector*.
