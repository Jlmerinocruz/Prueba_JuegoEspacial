shader_type spatial;
// El pulsar: una estrella de neutrones que gira muy rápido. De sus polos magnéticos salen
// dos haces de luz que barren el espacio como un faro. Alrededor tiene un disco brillante
// (el viento de partículas que avienta por el ecuador) y un brillo en forma de reloj de arena:
// es el "borrón" de los haces, porque giran tan rápido que el ojo ve el cono completo.
//
// Va en una esfera enorme alrededor del pulsar, vista por dentro (la cámara queda adentro).
// Todo se calcula con fórmulas a lo largo del rayo de la cámara: no hay mallas de los haces.
// espacio.gd mueve "eje_haz" cada cuadro, así el destello en la estación va sincronizado.
render_mode unshaded, blend_add, depth_draw_never, cull_front, fog_disabled, shadows_disabled;

uniform vec3 eje_rot = vec3(0.0, 1.0, 0.0);   // eje de giro
uniform vec3 eje_haz = vec3(1.0, 0.0, 0.0);   // hacia dónde apunta el haz ahora
uniform float omega = 7.85;                   // qué tan rápido gira (radianes por segundo)
uniform float inclinacion = 0.87;             // ángulo entre el haz y el eje de giro
uniform float largo_haz = 3500.0;
uniform float ancho_haz = 22.0;
uniform float apertura = 0.045;               // qué tanto se abre el haz al alejarse
uniform float radio_disco = 1500.0;
uniform float radio_estrella = 18.0;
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

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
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
	// Mirando a lo largo del haz el rayo cruza mucha más luz (por eso ciega cuando te apunta).
	float path = 1.77 / max(sqrt(den), w / largo_haz);
	float flick = 0.75 + 0.5 * vnoise(vec2(s * 0.01 - TIME * 40.0, 0.0));  // el haz "hierve"
	return exp(-(dist * dist) / (w * w)) * exp(-s / largo_haz) * path * (ancho_haz / w) * flick * smoothstep(radio_estrella * 0.5, radio_estrella * 3.0, s);
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 rd = normalize(wpos - ro);
	vec3 c = NODE_POSITION_WORLD;
	vec3 A = normalize(eje_rot);
	vec3 B = normalize(eje_haz);
	vec3 col = vec3(0.0);

	// 1) La estrella: un punto blanco que quema, con un halo que se desvanece.
	float tc = max(dot(c - ro, rd), 0.0);
	float b = length(ro + rd * tc - c);
	col += vec3(0.85, 0.92, 1.0) * (step(b, radio_estrella) * 40.0 + pow(radio_estrella * 4.0 / (b + radio_estrella * 4.0), 2.2) * 6.0);
	col += vec3(0.45, 0.55, 1.0) * exp(-b / 900.0) * 0.25;

	// 2) Los dos haces, con una estela detrás (borrón por lo rápido que giran).
	float beams = 0.0;
	for (int i = 0; i < 10; i++) {
		float back = float(i) * 0.045;
		float wgt = i == 0 ? 1.0 : 0.3 * exp(-float(i) * 0.3);
		vec3 bb = rot(B, A, -back);
		beams += (beam(ro, rd, c, bb) + beam(ro, rd, c, -bb)) * wgt;
	}
	col += vec3(0.62, 0.8, 1.0) * beams * 0.9;

	// 3) El disco del ecuador: muy brillante cerca de la estrella, con anillos y grumos que giran.
	float dn = dot(rd, A);
	if (abs(dn) > 1e-4) {
		float tp = dot(c - ro, A) / dn;
		if (tp > 0.0) {
			vec3 p = ro + rd * tp - c;
			float r = length(p);
			vec3 u = normalize(cross(A, abs(A.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0)));
			vec3 v = cross(A, u);
			float ang = atan(dot(p, v), dot(p, u));
			float swirl = ang + TIME * 0.6 - r * 0.004;
			float grain = vnoise(vec2(swirl * 6.0, r * 0.012)) * 0.6 + vnoise(vec2(swirl * 17.0, r * 0.04)) * 0.4;
			float rings = 0.85 + 0.15 * sin(r * 0.025 - TIME * 3.0) + exp(-pow((r - radio_disco * 0.55) / (radio_disco * 0.06), 2.0)) * 2.0;
			float prof = (exp(-r / (radio_disco * 0.25)) * 3.0 + exp(-r / (radio_disco * 0.6)) * 0.6)
				* smoothstep(radio_estrella * 2.0, radio_estrella * 8.0, r) * smoothstep(radio_disco * 1.2, radio_disco * 0.5, r);
			float thin = 1.0 / max(abs(dn), 0.08);  // de canto se ve más grueso y brillante
			col += mix(vec3(0.55, 0.6, 1.0), vec3(0.9, 0.95, 1.0), exp(-r / 250.0)) * prof * rings * (0.5 + grain) * thin * 0.9;
		}
	}

	// 4) El cono borroso (reloj de arena) y un poco de nebulosa: se muestrea a lo largo del rayo.
	float R = largo_haz * 1.3;
	float tb = dot(c - ro, rd);
	float h2 = R * R - (dot(ro - c, ro - c) - tb * tb);
	if (h2 > 0.0) {
		float h = sqrt(h2);
		float t0 = max(tb - h, 0.0);
		float t1 = tb + h;
		float dt = (t1 - t0) / 28.0;
		float jit = hash(FRAGCOORD.xy + TIME);
		float haze = 0.0;
		for (int i = 0; i < 28; i++) {
			vec3 p = ro + rd * (t0 + (float(i) + jit) * dt) - c;
			float r = length(p) + 1.0;
			float th = acos(clamp(abs(dot(p, A)) / r, 0.0, 1.0));
			float cone = exp(-pow((th - inclinacion) / 0.06, 2.0)) * exp(-r / (largo_haz * 0.3)) * smoothstep(largo_haz * 0.8, largo_haz * 0.2, r);
			float neb = exp(-r / 900.0) * (0.3 + 0.7 * vnoise(p.xz * 0.003 + p.y * 0.002));
			haze += (cone * 1.2 + neb * 0.04) * smoothstep(radio_estrella * 3.0, radio_estrella * 30.0, r);
		}
		col += vec3(0.5, 0.65, 1.0) * haze * dt * 0.00025;
	}
	ALBEDO = col * brillo;
}
