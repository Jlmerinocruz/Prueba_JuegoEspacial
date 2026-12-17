shader_type spatial;
// El pulsar: una estrella de neutrones que gira muy rápido. De sus polos salen dos haces de
// luz, uno hacia arriba y otro hacia abajo, que dan vueltas como un faro inclinado.
// Alrededor tiene su nebulosa: una nube 3D de gas con un anillo grueso en el ecuador
// (el viento de partículas que avienta la estrella), chorros en los polos y filamentos.
// La nube brilla con la luz de la estrella, tiene polvo que tapa lo de atrás,
// y se enciende por donde pasan los haces.
//
// Va en una esfera enorme alrededor del pulsar, vista por dentro (la cámara queda adentro).
// La nube se calcula marchando a lo largo del rayo de la cámara (raymarching volumétrico).
// espacio.gd mueve "eje_haz" cada cuadro, así el destello en la estación va sincronizado.
render_mode unshaded, blend_add, depth_draw_never, cull_front, fog_disabled, shadows_disabled;

uniform vec3 eje_rot = vec3(0.0, 1.0, 0.0);   // eje de giro (casi vertical)
uniform vec3 eje_haz = vec3(0.0, 1.0, 0.0);   // hacia dónde apunta el haz de arriba ahora
uniform float omega = 7.85;                   // qué tan rápido gira (radianes por segundo)
uniform float inclinacion = 0.3;              // ángulo entre el haz y el eje de giro
uniform float largo_haz = 6500.0;
uniform float ancho_haz = 20.0;
uniform float apertura = 0.03;                // qué tanto se abre el haz al alejarse
uniform float radio_nube = 3000.0;
uniform float radio_estrella = 16.0;
uniform float brillo = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 rot(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Ruido con detalle: grumos grandes y filamentos finos (crestas).
float fbm3(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		float n = noise3(p);
		s += a * (i < 2 ? n : 1.0 - abs(n * 2.0 - 1.0));
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

// Brillo de un haz (media recta desde c hacia b) visto por el rayo ro + t*rd.
float beam(vec3 ro, vec3 rd, vec3 c, vec3 b) {
	vec3 w0 = ro - c;
	float k = dot(rd, b);
	float den = max(1.0 - k * k, 0.0);
	float d = dot(rd, w0);
	float e = dot(b, w0);
	float t = den < 1e-6 ? 0.0 : (k * e - d) / den;
	t = max(t, 0.0);
	vec3 p = ro + rd * t;
	float s = max(dot(p - c, b), 0.0);
	float dist = length(p - (c + b * s));
	float w = ancho_haz + s * apertura;
	float path = 1.77 / max(sqrt(den), w / largo_haz);
	float flick = 0.88 + 0.24 * noise3(vec3(s * 0.0012 - TIME * 9.0, 0.37, 0.61));  // el haz "hierve"
	return exp(-(dist * dist) / (w * w)) * exp(-s / largo_haz) * path * (ancho_haz / w) * flick * smoothstep(radio_estrella * 0.5, radio_estrella * 3.0, s);
}

// Qué tan adentro del haz b está el punto p (relativo a la estrella): 1 adentro, 0 lejos.
float en_haz(vec3 p, vec3 b) {
	float s = dot(p, b);
	if (s <= 0.0) return 0.0;
	float w = 70.0 + s * 0.07;
	vec3 q = p - b * s;
	return exp(-dot(q, q) / (w * w));
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(wpos - ro);
	vec3 c = NODE_POSITION_WORLD;
	vec3 A = normalize(eje_rot);
	vec3 B = normalize(eje_haz);
	vec3 U = normalize(cross(A, abs(A.x) < 0.9 ? vec3(1, 0, 0) : vec3(0, 0, 1)));
	vec3 V = cross(A, U);
	vec3 col = vec3(0.0);
	float T = 1.0;  // cuánta luz de atrás sigue pasando (el polvo la va tapando)

	// 1) La nebulosa en 3D: se marcha por dentro de una esfera alrededor de la estrella.
	float tb = dot(c - ro, rd);
	float h2 = radio_nube * radio_nube - (dot(ro - c, ro - c) - tb * tb);
	if (h2 > 0.0) {
		float h = sqrt(h2);
		float t0 = max(tb - h, 0.0);
		float t1 = tb + h;
		const int PASOS = 56;
		float dt = (t1 - t0) / float(PASOS);
		float jit = hash(FRAGCOORD.xy + fract(TIME) * 37.0);
		float giro = TIME * 0.04;  // la nube gira despacito con la estrella
		for (int i = 0; i < PASOS; i++) {
			vec3 p = ro + rd * (t0 + (float(i) + jit) * dt) - c;
			float r = length(p) + 1.0;
			float y = dot(p, A);
			vec2 xz = vec2(dot(p, U), dot(p, V));
			float rho = length(xz);
			// Coordenadas de la nube en su propio marco, girando (más rápido cerca del centro).
			float ang = giro * (1.0 + 600.0 / (rho + 300.0));
			vec2 xr = vec2(xz.x * cos(ang) - xz.y * sin(ang), xz.x * sin(ang) + xz.y * cos(ang));
			vec3 q = vec3(xr.x, y, xr.y) * 0.0014;
			// La forma: anillo ancho del ecuador, anillo interior más fino, chorros y envolvente.
			float toro = exp(-pow((rho - 1000.0) / 340.0, 2.0) - pow(y / (150.0 + rho * 0.1), 2.0));
			float anillo = exp(-pow((rho - 380.0) / 80.0, 2.0) - pow(y / 50.0, 2.0));
			float chorro = exp(-pow(rho / (60.0 + abs(y) * 0.18), 2.0)) * exp(-abs(y) / 900.0) * smoothstep(40.0, 200.0, abs(y));
			float borde = 1.0 - smoothstep(radio_nube * 0.55, radio_nube * 0.95, r);  // sin orilla dura
			float env = exp(-pow(r / 1700.0, 2.0));
			float n = fbm3(q + vec3(0.0, TIME * 0.01, 0.0));
			float grumos = smoothstep(0.32, 0.85, n);
			float dens = (toro * (0.25 + 1.6 * grumos) + anillo * (1.2 + 0.8 * grumos) + chorro * (0.5 + grumos) + env * grumos * grumos * 0.35) * borde;
			if (dens < 0.002) continue;
			// Luz: la estrella ilumina más lo cercano; los haces encienden la nube por donde pasan.
			float luz_estrella = 0.35 + 220.0 / (r + 100.0);
			float luz_haz = (en_haz(p, B) + en_haz(p, -B)) * 14.0;
			vec3 tinte = mix(vec3(0.75, 0.85, 1.0), vec3(0.45, 0.42, 1.0), smoothstep(150.0, 900.0, r));
			tinte = mix(tinte, vec3(0.75, 0.32, 0.85), smoothstep(700.0, 1700.0, r) * 0.7);  // orilla violeta
			tinte = mix(tinte, vec3(0.95, 0.55, 0.45), smoothstep(0.62, 0.9, n) * smoothstep(500.0, 1100.0, rho) * 0.5);  // filamentos rojizos
			vec3 em = tinte * luz_estrella + vec3(0.7, 0.85, 1.0) * luz_haz;
			// El polvo: los grumos densos absorben (por eso se ve con volumen y no plano).
			float sigma = dens * 0.0028;
			float a = exp(-sigma * dt);
			col += T * em * dens * (1.0 - a) / max(sigma, 1e-6) * 0.0016;
			T *= a;
			if (T < 0.02) break;
		}
	}

	// 2) La estrella: un punto blanco que quema, con un halo (la nube lo tapa un poco).
	float b = length(ro + rd * max(tb, 0.0) - c);
	float Tc = sqrt(T);
	col += vec3(0.85, 0.92, 1.0) * (step(b, radio_estrella) * 40.0 + pow(radio_estrella * 5.0 / (b + radio_estrella * 5.0), 2.2) * 7.0) * Tc;
	col += vec3(0.45, 0.55, 1.0) * exp(-b / 700.0) * 0.12;

	// 3) Los dos haces (arriba y abajo), con una estela detrás por lo rápido que giran.
	float beams = 0.0;
	for (int i = 0; i < 10; i++) {
		float back = float(i) * 0.06;
		float wgt = i == 0 ? 1.0 : 0.32 * exp(-float(i) * 0.28);
		vec3 bb = rot(B, A, -back);
		beams += (beam(ro, rd, c, bb) + beam(ro, rd, c, -bb)) * wgt;
	}
	col += vec3(0.62, 0.8, 1.0) * beams * 0.9 * mix(1.0, Tc, 0.6);

	ALBEDO = col * brillo;
}
