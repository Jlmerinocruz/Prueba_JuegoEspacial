// Júpiter de cerca: franjas de nubes que corren a distintas velocidades, remolinos que se
// enroscan entre ellas, tormentas blancas y la Gran Mancha Roja.
// La luz del Sol se calcula pixel por pixel: un lado de día, una línea de amanecer suave
// y un lado de noche negro de verdad.
shader_type spatial;
render_mode specular_disabled, fog_disabled;

uniform vec3 color_zona : source_color = vec3(0.93, 0.88, 0.78);    // franjas claras
uniform vec3 color_cinturon : source_color = vec3(0.62, 0.42, 0.28); // franjas oscuras
uniform vec3 color_polo : source_color = vec3(0.45, 0.42, 0.42);
uniform vec3 color_mancha : source_color = vec3(0.72, 0.3, 0.17);
uniform vec3 color_aire : source_color = vec3(0.55, 0.7, 1.0);       // neblina azul en el borde
uniform float velocidad = 1.0;
uniform vec3 dir_sol = vec3(1.0, 0.0, 0.0);   // hacia dónde está el Sol (para los rayos del lado de noche)

varying vec3 p;

float hash(vec3 q) {
	q = fract(q * 0.3183099 + vec3(0.71, 0.113, 0.419));
	q *= 17.0;
	return fract(q.x * q.y * q.z * (q.x + q.y + q.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Ruido con detalle: "detail" dice cuántas capas finas se agregan (menos donde un pixel ya cubre mucho).
float fbm(vec3 x, float detail) {
	float v = 0.0;
	float a = 0.5;
	float tot = 0.0;
	for (int i = 0; i < 9; i++) {
		float w = clamp(detail - float(i), 0.0, 1.0);
		if (w <= 0.0) {
			break;
		}
		v += a * noise(x) * w;
		tot += a * w;
		x = x * 2.03 + vec3(1.7, 9.2, 3.3);
		a *= 0.5;
	}
	return v / max(tot, 0.001);
}

vec3 spin(vec3 q, float a) {
	return vec3(q.x * cos(a) - q.z * sin(a), q.y, q.x * sin(a) + q.z * cos(a));
}

void vertex() {
	p = normalize(VERTEX);
}

void fragment() {
	// Normal perfecta de esfera (la malla tiene caras planas).
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(p, 0.0)).xyz);
	// Cuánto detalle cabe en un pixel aquí.
	float px = length(fwidth(p));
	float detail = clamp(-log2(px * 6.0) - 1.0, 1.0, 9.0);

	float t = TIME * velocidad;
	float lat = p.y;
	// Cada franja corre a su velocidad (unas al este, otras al oeste).
	float jet = sin(lat * 31.0) * 0.012 + sin(lat * 67.0 + 1.0) * 0.005;
	vec3 q = spin(p, t * 0.002 + t * jet);

	// Remolinos: el ruido se tuerce con otro ruido (como el humo), estirado a lo largo de las franjas.
	vec3 s = q * vec3(4.0, 14.0, 4.0);
	vec3 w1 = vec3(fbm(s + vec3(0.0, 0.0, t * 0.01), min(detail, 4.0)), fbm(s + vec3(5.2, 1.3, 2.8), min(detail, 4.0)), 0.0);
	vec3 w2 = vec3(fbm(s * 2.0 + w1 * 3.0 + vec3(1.7, 9.2, t * 0.02), min(detail, 5.0)), fbm(s * 2.0 + w1 * 3.0 + vec3(8.3, 2.8, 4.1), min(detail, 5.0)), 0.0);
	float n = fbm(s * 3.0 + vec3(w2.x * 5.0, w2.y * 1.2, w2.x * 5.0), detail);

	// Las franjas, con bordes ondulados por los remolinos.
	float wl = lat + (w2.x - 0.5) * 0.05 + (n - 0.5) * 0.025;
	// Las franjas finas se apagan donde no caben en un pixel (si no, se ven rayitas temblorosas).
	float aa = clamp(1.0 / (fwidth(wl) * 93.0 * 4.0), 0.0, 1.0);
	float belts = smoothstep(-0.25, 0.25, sin(wl * 22.0) + 0.4 * sin(wl * 47.0 + 0.7) + 0.25 * aa * sin(wl * 93.0));
	vec3 col = mix(color_zona, color_cinturon, belts);
	// Variaciones de tono dentro de cada franja: más rojizo, más café, más blanco.
	col *= 0.82 + 0.36 * n;
	col = mix(col, col * vec3(1.08, 0.92, 0.8), smoothstep(0.4, 0.8, w2.y) * belts);
	col = mix(col, vec3(0.97, 0.95, 0.9), smoothstep(0.62, 0.8, n) * (1.0 - belts) * 0.6);
	// Hacia los polos se vuelve gris azulado y con manchas.
	col = mix(col, color_polo * (0.8 + 0.4 * n), smoothstep(0.55, 0.85, abs(lat)));

	// Tormentas blancas ovaladas, en fila sobre algunas franjas.
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		vec3 c = normalize(vec3(cos(fi * 2.4), -0.42 + 0.03 * sin(fi * 7.0), sin(fi * 2.4)));
		c = spin(c, -t * 0.004);
		float d = length((q - c) * vec3(1.0, 2.4, 1.0));
		float storm = smoothstep(0.045, 0.02, d + (n - 0.5) * 0.02);
		col = mix(col, vec3(0.97, 0.95, 0.92) * (0.9 + 0.2 * n), storm * 0.9);
	}
	// La Gran Mancha Roja, con su remolino adentro.
	vec3 spot = spin(normalize(vec3(0.55, -0.35, -0.75)), -t * 0.003);
	vec3 dq = (q - spot) * vec3(1.0, 2.0, 1.0);
	float sd = length(dq);
	float swirl = sd < 0.25 ? fbm(vec3(atan(dq.x, dq.z) * 3.0 + sd * 40.0 - t * 0.2, sd * 60.0, 1.0), min(detail, 5.0)) : 0.5;
	float grs = smoothstep(0.17, 0.11, sd + (n - 0.5) * 0.04);
	col = mix(col, color_mancha * (0.75 + 0.5 * swirl), grs);
	col = mix(col, vec3(0.95, 0.85, 0.75), smoothstep(0.02, 0.0, abs(sd - 0.165)) * 0.5);

	// Neblina azulada en el borde del planeta (la atmósfera vista de lado).
	float mu = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	col = mix(col, color_aire * 0.6, pow(1.0 - mu, 4.0) * 0.6);
	ALBEDO = col * 0.85;

	// Del lado de noche, de vez en cuando, relámpagos dentro de las nubes.
	float night = smoothstep(0.0, -0.15, dot(p, normalize((inverse(MODEL_MATRIX) * vec4(dir_sol, 0.0)).xyz)));
	if (night > 0.0) {
		vec3 cell = floor(q * 260.0);
		float flash = hash(cell + floor(TIME * 2.0 + hash(cell) * 7.0));
		if (flash > 0.9993) {
			float d = length(fract(q * 260.0) - 0.5);
			float fade = 1.0 - fract(TIME * 2.0 + hash(cell) * 7.0);
			EMISSION = vec3(0.7, 0.8, 1.0) * smoothstep(0.5, 0.0, d) * fade * fade * night * 6.0;
		}
	}
	ROUGHNESS = 1.0;
}

void light() {
	// Luz con un amanecer suave (la atmósfera dispersa la luz un poco más allá de la línea).
	float nl = dot(NORMAL, LIGHT);
	float day = smoothstep(-0.08, 0.35, nl) * max(nl + 0.08, 0.0) / 1.08;
	vec3 dawn = mix(vec3(1.0, 0.55, 0.3), vec3(1.0), smoothstep(-0.05, 0.25, nl));
	DIFFUSE_LIGHT += day * dawn * ATTENUATION * LIGHT_COLOR / PI;
}
