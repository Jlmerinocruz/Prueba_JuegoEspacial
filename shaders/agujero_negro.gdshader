// Agujero negro con disco de acreción (inspirado en las películas de ciencia ficción).
// Cada píxel lanza un rayo de luz que se dobla por la gravedad del agujero:
// - si el rayo cae adentro, el píxel es negro (la sombra),
// - si cruza el disco, toma su color (por eso se ve el disco por arriba y por abajo),
// - si se escapa, muestra las estrellas que hay detrás, pero deformadas.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform float rs = 500.0;                 // tamaño del agujero (radio del horizonte) en metros
uniform float radio_impostor = 16.0;      // tamaño de la esfera que lo contiene, en unidades de rs
uniform vec3 normal_disco = vec3(0.0, 1.0, 0.0);
uniform float disco_interno = 3.0;
uniform float disco_externo = 11.0;
uniform float brillo_disco = 5.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise2(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(vec3(i, 1.0));
	float b = hash(vec3(i + vec2(1, 0), 1.0));
	float c = hash(vec3(i + vec2(0, 1), 1.0));
	float d = hash(vec3(i + vec2(1, 1), 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec3 stars(vec3 d) {
	vec3 cell = floor(d * 280.0);
	float h = hash(cell);
	if (h > 0.996) {
		float dist = length(d * 280.0 - (cell + 0.5));
		float bright = (h - 0.996) / 0.004;
		vec3 tint = mix(vec3(0.7, 0.8, 1.0), vec3(1.0, 0.85, 0.7), hash(cell + 3.1));
		return tint * smoothstep(0.55, 0.0, dist) * (0.3 + bright * 1.6);
	}
	return vec3(0.0);
}

// Ruido que da la vuelta completa sin costura: "y" es el ángulo (0..1 = una vuelta) por "period".
float noise_p(vec2 x, float period) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float y0 = mod(i.y, period);
	float y1 = mod(i.y + 1.0, period);
	float a = hash(vec3(i.x, y0, 2.0));
	float b = hash(vec3(i.x + 1.0, y0, 2.0));
	float c = hash(vec3(i.x, y1, 2.0));
	float d = hash(vec3(i.x + 1.0, y1, 2.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm_p(vec2 x, float period) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 6; i++) {
		v += a * noise_p(x, period);
		x *= 2.0;
		period *= 2.0;
		x.x += 3.7;
		a *= 0.5;
	}
	return v;
}

vec3 disk_color(vec3 hit, vec3 ray_dir, vec3 n) {
	float r = length(hit);
	float x = (r - disco_interno) / (disco_externo - disco_interno);
	// Ángulo alrededor del disco, para los remolinos que giran.
	vec3 u = normalize(cross(n, abs(n.x) < 0.9 ? vec3(1, 0, 0) : vec3(0, 0, 1)));
	vec3 w = cross(n, u);
	float ang = atan(dot(hit, w), dot(hit, u));
	float spin = TIME * 7.0 / pow(r, 1.5);   // lo de adentro gira más rápido
	// El gas forma hilos largos y delgados que dan vueltas (ruido muy estirado a lo largo de la órbita).
	float a2 = fract((ang + spin) / 6.2831853);   // 0..1 = una vuelta
	float lanes = fbm_p(vec2(r * 12.0 + fbm_p(vec2(r * 3.0, a2 * 8.0), 8.0) * 2.0, a2 * 6.0), 6.0);
	float fine = fbm_p(vec2(r * 40.0, a2 * 24.0), 24.0);
	float swirl = noise_p(vec2(r * 3.0, a2 * 30.0), 30.0) * 0.5 + lanes * 0.7 + fine * 0.3;
	// Grumos de gas muy caliente que dan vueltas y se encienden y apagan.
	float knots = noise_p(vec2(r * 2.0 - TIME * 0.3, fract((ang + spin * 1.2) / 6.2831853) * 18.0), 18.0);
	swirl += smoothstep(0.7, 0.95, knots) * (0.8 + 0.6 * sin(TIME * 3.0 + r));
	float rings = 0.8 + 0.2 * sin(r * 6.0 + swirl * 4.0);
	// Caliente y casi blanco adentro, naranja y rojo afuera.
	vec3 hot = vec3(1.0, 0.95, 0.85);
	vec3 mid = vec3(1.0, 0.6, 0.22);
	vec3 cold = vec3(0.5, 0.12, 0.03);
	vec3 col = x < 0.25 ? mix(hot, mid, x / 0.25) : mix(mid, cold, (x - 0.25) / 0.75);
	float energy = pow(disco_interno / r, 1.8) * (0.35 + 0.8 * swirl) * rings;
	// El lado del disco que viene hacia ti brilla mucho más y se ve más blanco-azulado;
	// el que se aleja, más rojo y apagado (efecto Doppler).
	vec3 tangent = normalize(cross(n, hit));
	float toward = dot(tangent, -ray_dir) * sqrt(1.0 / max(r, 1.0)) * 1.6;
	float beam = pow(clamp(1.0 + toward, 0.15, 2.0), 3.0);
	col = mix(col, col * vec3(0.8, 0.95, 1.25), clamp(toward, 0.0, 1.0));
	col = mix(col, col * vec3(1.2, 0.6, 0.4), clamp(-toward, 0.0, 1.0));
	// Cerca del borde de adentro la gravedad "enrojece" la luz.
	col *= mix(vec3(1.0, 0.55, 0.35), vec3(1.0), smoothstep(0.0, 0.15, x));
	float edge = smoothstep(0.0, 0.04, x) * smoothstep(1.0, 0.7, x);
	float breath = 0.85 + 0.15 * sin(TIME * 0.8) * sin(TIME * 0.31);  // el disco "respira"
	return col * energy * beam * edge * brillo_disco * breath;
}

void fragment() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rd = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 n = normalize(normal_disco);

	vec3 pos = (wpos - center) / rs;
	vec3 vel = rd;
	vec3 hv = cross(pos, vel);
	float h2 = dot(hv, hv);

	vec3 col = vec3(0.0);
	float trans = 1.0;
	bool escaped = false;
	for (int i = 0; i < 400; i++) {
		float r = length(pos);
		if (r < 1.0) {
			trans = 0.0;  // cayó al agujero
			break;
		}
		if (r > radio_impostor + 0.5 && dot(pos, vel) > 0.0) {
			escaped = true;
			break;
		}
		float dt = clamp(0.05 * r, 0.015, 1.5);
		vec3 acc = -1.5 * h2 * pos / pow(r, 5.0);  // la gravedad dobla el rayo
		vel += acc * dt;
		vec3 npos = pos + vel * dt;
		float d0 = dot(pos, n);
		float d1 = dot(npos, n);
		if (d0 * d1 < 0.0) {
			vec3 hit = mix(pos, npos, d0 / (d0 - d1));
			float hr = length(hit);
			if (hr > disco_interno && hr < disco_externo) {
				vec3 dc = disk_color(hit, normalize(vel), n);
				float a = clamp(0.92 * smoothstep(disco_externo, disco_externo * 0.8, hr), 0.0, 1.0);
				col += trans * dc;
				trans *= 1.0 - a;
			}
		}
		pos = npos;
		if (trans < 0.02) {
			break;
		}
	}
	if (escaped) {
		col += trans * stars(normalize(vel));
	}
	ALBEDO = col;
}
