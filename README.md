# Juego Espacial · Prototipo de gravedad cero

Estás dentro de una pequeña estación espacial sin gravedad. Si te impulsas, sigues flotando hasta chocar con algo o agarrarte de cualquier superficie. Por las ventanas se ve un planeta gigante.

**La estación:** un nodo central redondo y cuatro módulos: el **Laboratorio** (largo, con pantallas y una ventana al fondo), la **Habitación** (donde empiezas, con sacos de dormir), la **Cúpula** (domo de ventanas para ver el planeta) y la **Esclusa** (la compuerta para salir al espacio; por ahora está cerrada).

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
| Propulsor de emergencia | **Espacio** (Shift + Espacio para ir hacia atrás). Se recarga al agarrarte |
| Liberar el ratón | Esc (haz clic en la ventana para volver) |

## Archivos

- `main.tscn`: la escena principal: sol, planeta, cielo, estación y jugador.
- `station.gd`: construye la estación con código (módulos, ventanas, paneles, luces). En `_build_station()` puedes cambiar el largo de cada módulo o dónde van sus ventanas.
- `shaders/`: el cielo con estrellas y el planeta gaseoso.
- `player.tscn` / `player.gd`: el astronauta y toda la lógica de gravedad cero.
- `ui/`: los dibujos de la mano.

Los números del movimiento (largo del brazo, balanceo, propulsor, rebote) se pueden cambiar seleccionando el nodo **Jugador** y mirando el panel *Inspector*.
