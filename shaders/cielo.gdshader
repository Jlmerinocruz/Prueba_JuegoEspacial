// Cielo del espacio: casi negro, con estrellas como puntitos y (si se quiere) un sol lejano.
shader_type sky;

uniform float brillo_estrellas = 1.0;
uniform float via_lactea = 0.0;   // franja tenue; 0 = nada

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 col = vec3(0.0);

	// Estrellas: dividimos el cielo en celditas y unas pocas tienen una estrella.
	vec3 cell = floor(d * 280.0);
	float h = hash(cell);
	if (h > 0.996) {
		float dist = length(d * 280.0 - (cell + 0.5));
		float bright = (h - 0.996) / 0.004;
		vec3 tint = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), hash(cell + 3.1));
		col += tint * smoothstep(0.55, 0.0, dist) * (0.3 + bright * 1.6) * brillo_estrellas;
	}

	float band = exp(-pow(dot(d, normalize(vec3(0.3, 1.0, 0.2))) * 3.5, 2.0));
	col += vec3(0.03, 0.025, 0.04) * band * via_lactea;

	// Sol lejano (solo si la luz "Luz" está configurada para salir en el cielo).
	if (LIGHT0_ENABLED) {
		float s = dot(d, LIGHT0_DIRECTION);
		col += LIGHT0_COLOR * (smoothstep(0.99985, 0.99993, s) * 8.0 + pow(max(s, 0.0), 800.0) * 0.6);
	}
	COLOR = col;
}
