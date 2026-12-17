// La superficie del Sol de cerca: miles de granos de plasma que hierven (celdas brillantes
// con orillas oscuras), manchas solares con su centro negro y su orilla rayada, zonas
// brillantes cerca del borde y el borde más oscuro y rojizo, como en las fotos de verdad.
// Brilla más que blanco: el resplandor (glow) y la exposición de la cámara hacen que deslumbre.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform float intensidad = 1.0;

varying vec3 p;

vec3 hash3(vec3 q) {
	q = vec3(dot(q, vec3(127.1, 311.7, 74.7)), dot(q, vec3(269.5, 183.3, 246.1)), dot(q, vec3(113.5, 271.9, 124.6)));
	return fract(sin(q) * 43758.5453);
}

float hash(vec3 q) {
	return hash3(q).x;
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 x, int oct) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < oct; i++) {
		v += a * noise(x);
		x = x * 2.07 + 3.1;
		a *= 0.5;
	}
	return v;
}

// Granos: celdas de Voronoi que se mueven. Devuelve el brillo del grano: centro brillante
// (cada grano un poco distinto) y orillas oscuras y suaves (donde el plasma se hunde).
float granules(vec3 x, float t) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int k = 0; k < 27; k++) {
		vec3 o = vec3(float(k % 3), float((k / 3) % 3), float(k / 9)) - 1.0;
		vec3 h = hash3(i + o);
		vec3 c = o + 0.5 + 0.4 * sin(t + 6.2831 * h);
		float d = length(c - f);
		if (d < d1) {
			d2 = d1;
			d1 = d;
			id = h.y;
		} else if (d < d2) {
			d2 = d;
		}
	}
	float edge = smoothstep(0.0, 0.12, d2 - d1);        // orillas oscuras delgadas
	float dome = 1.0 - smoothstep(0.0, 0.9, d1);          // el centro del grano brilla más
	return edge * (0.55 + 0.45 * dome) * (0.8 + 0.4 * id);
}

void vertex() {
	p = normalize(VERTEX);
}

void fragment() {
	vec3 n = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(p, 0.0)).xyz);
	float mu = clamp(dot(n, VIEW), 0.0, 1.0);   // 1 en el centro del disco, 0 en el borde
	float t = TIME * 0.25;
	float px = length(fwidth(p));

	// Dos tamaños de grano: el fino solo donde cabe en la pantalla.
	vec3 warp = vec3(fbm(p * 30.0 + t * 0.1, 3), fbm(p * 30.0 + 7.0, 3), fbm(p * 30.0 - 4.0, 3)) * 0.6;
	float g1 = granules(p * 70.0 + warp * 1.5, t * 2.0);
	float fine = smoothstep(0.004, 0.001, px);
	float g2 = fine > 0.0 ? granules(p * 420.0 + warp * 5.0, t * 3.0) : 0.5;
	float gran = mix(g1, g1 * (0.75 + 0.4 * g2), fine);
	float super = fbm(p * 12.0 + t * 0.05, 4);

	// Manchas solares: centro (umbra) muy oscuro y orilla (penumbra) con rayitas.
	float sp = fbm(p * 6.0 + 21.0, 5);
	float umbra = smoothstep(0.71, 0.74, sp);
	float pen = smoothstep(0.66, 0.7, sp);
	float rays = 0.7 + 0.3 * sin(atan(p.x - p.z, p.y) * 300.0 + sp * 80.0);

	// Color según la "temperatura": más blanco en el centro, naranja y rojo en el borde.
	vec3 white = vec3(1.0, 0.72, 0.38);
	vec3 orange = vec3(0.95, 0.38, 0.08);
	vec3 col = mix(orange, white, pow(mu, 0.5));
	// Oscurecimiento hacia el borde (como en las fotos del Sol).
	float limb = 1.0 - 0.6 * (1.0 - mu) - 0.25 * (1.0 - mu) * (1.0 - mu);
	col *= limb;
	col *= 0.25 + 0.95 * gran + 0.3 * super;
	// Fáculas: manchas brillantes que se notan cerca del borde.
	col += vec3(1.0, 0.8, 0.5) * smoothstep(0.6, 0.75, fbm(p * 25.0 + 5.0, 4)) * (1.0 - mu) * 0.5;
	col *= 1.0 - pen * 0.55 * rays;
	col *= 1.0 - umbra * 0.85;
	ALBEDO = col * intensidad;
}
