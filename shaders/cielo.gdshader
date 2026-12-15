// Cielo del espacio: estrellas, una franja tenue de vía láctea y el disco del sol.
shader_type sky;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 col = vec3(0.0);

	// Estrellas: dividimos el cielo en celditas y algunas tienen una estrella.
	vec3 cell = floor(d * 280.0);
	float h = hash(cell);
	if (h > 0.996) {
		float dist = length(d * 280.0 - (cell + 0.5));
		float bright = (h - 0.996) / 0.004;
		vec3 tint = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), hash(cell + 3.1));
		col += tint * smoothstep(0.55, 0.0, dist) * (0.4 + bright * 2.5);
	}

	// Franja de la vía láctea, muy tenue.
	float band = exp(-pow(dot(d, normalize(vec3(0.3, 1.0, 0.2))) * 3.5, 2.0));
	col += vec3(0.05, 0.042, 0.065) * band;

	// El sol (sale de la luz "Sol" de la escena).
	if (LIGHT0_ENABLED) {
		float s = dot(d, LIGHT0_DIRECTION);
		col += LIGHT0_COLOR * (smoothstep(0.99975, 0.9999, s) * 60.0 + pow(max(s, 0.0), 400.0) * 2.0 + pow(max(s, 0.0), 25.0) * 0.06);
	}
	COLOR = col;
}
