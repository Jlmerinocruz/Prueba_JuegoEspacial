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
| Agarrarte de un asidero | Mantén **clic izquierdo** mirando una barra amarilla (la mira se pone naranja si está a tu alcance). No frenas en seco: el brazo absorbe el golpe poco a poco |
| Impulsarte | Estando agarrado, mantén **clic derecho** (la vista se queda fija) y haz un movimiento rápido del ratón: arriba = hacia donde miras, abajo = hacia atrás, a los lados = de lado. Más rápido = más fuerte |
| Soltarte | Suelta el clic izquierdo: sigues flotando con la inercia que traías |
| Propulsor de emergencia | **Espacio** (Shift + Espacio para ir hacia atrás). Se recarga al agarrarte |
| Liberar el ratón | Esc (haz clic en la ventana para volver) |

## Archivos

- `main.tscn`: la nave (cubos CSG), luces, asideros y cajas flotantes.
- `player.tscn` / `player.gd`: el astronauta y toda la lógica de gravedad cero.
- `handhold.tscn`: un asidero. Cópialo en el editor para poner más.

Los números del movimiento (velocidad de impulso, propulsor, rebote) se pueden cambiar seleccionando el nodo **Jugador** y mirando el panel *Inspector*.
