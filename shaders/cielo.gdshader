// Cielo del espacio: negro, con muchísimas estrellas como puntitos de distintos brillos y
// colores (azuladas, blancas, amarillas, naranjas), y (si se quiere) un sol lejano.
// Con la exposición de la cámara, desde adentro de la estación casi no se ven (como en las fotos reales).
shader_type sky;

uniform float brillo_estrellas = 1.0;
uniform float via_lactea = 0.0;   // franja tenue; 0 = nada

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Una capa de estrellas: "cells" = qué tan juntas, "chance" = cuántas celdas tienen estrella.
vec3 layer(vec3 d, float cells, float chance, float power) {
	vec3 cell = floor(d * cells);
	float h = hash(cell);
	if (h < 1.0 - chance) {
		return vec3(0.0);
	}
	vec3 center = cell + 0.25 + 0.5 * vec3(hash(cell + 1.3), hash(cell + 2.7), hash(cell + 4.1));
	float dist = length(d * cells - center);
	float b = pow((h - (1.0 - chance)) / chance, power);   // pocas muy brillantes, muchas tenues
	float t = hash(cell + 3.1);
	vec3 tint = t < 0.2 ? vec3(0.65, 0.75, 1.0) : (t < 0.7 ? vec3(1.0, 0.97, 0.92) : (t < 0.9 ? vec3(1.0, 0.85, 0.6) : vec3(1.0, 0.65, 0.45)));
	return tint * b * exp(-dist * dist * 40.0);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 col = vec3(0.0);
	col += layer(d, 900.0, 0.02, 6.0) * 3.0;
	col += layer(d, 500.0, 0.012, 4.0) * 4.0;
	col += layer(d, 220.0, 0.006, 3.0) * 8.0;
	col *= brillo_estrellas;

	float band = exp(-pow(dot(d, normalize(vec3(0.3, 1.0, 0.2))) * 3.5, 2.0));
	col += vec3(0.03, 0.025, 0.04) * band * via_lactea;

	// Sol lejano (solo si la luz "Luz" está configurada para salir en el cielo): un disco que deslumbra.
	if (LIGHT0_ENABLED) {
		float s = dot(d, LIGHT0_DIRECTION);
		col += LIGHT0_COLOR * (smoothstep(0.99985, 0.99993, s) * 60.0 + pow(max(s, 0.0), 2000.0) * 4.0 + pow(max(s, 0.0), 80.0) * 0.08);
	}
	COLOR = col;
}
