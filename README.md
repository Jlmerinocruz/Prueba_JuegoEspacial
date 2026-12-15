# Juego Espacial · Prototipo de gravedad cero

Primer prototipo: estás dentro de una mini nave sin gravedad. Si te impulsas, sigues flotando hasta chocar con algo o agarrarte de un asidero (las barras amarillas).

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

- `main.tscn`: la nave (cubos CSG), luces, asideros y cajas flotantes.
- `player.tscn` / `player.gd`: el astronauta y toda la lógica de gravedad cero.
- `handhold.tscn`: una barra decorativa (te puedes agarrar de ella igual que de las paredes).

Los números del movimiento (velocidad de impulso, propulsor, rebote) se pueden cambiar seleccionando el nodo **Jugador** y mirando el panel *Inspector*.
