// Superficie del Sol: granos que hierven, manchas, y el borde más oscuro y rojizo.
shader_type spatial;
render_mode unshaded, fog_disabled;

uniform float intensidad = 1.1;   // qué tanto brilla (bajo para que no deslumbre)

varying vec3 p;

float hash(vec3 q) {
	q = fract(q * 0.3183099 + 0.1);
	q *= 17.0;
	return fract(q.x * q.y * q.z * (q.x + q.y + q.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 x) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(x);
		x *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	p = normalize(VERTEX);
}

void fragment() {
	float t = TIME * 0.15;
	// Los granos hierven (cambian de forma) y las manchas grandes se arrastran despacio.
	float g = fbm(p * 18.0 + vec3(t, -t, t * 0.7) + fbm(p * 6.0 + t) * 0.8);
	float big = fbm(p * 4.0 - vec3(t * 0.3));
	float spots = smoothstep(0.72, 0.78, fbm(p * 7.0 + 11.0));
	float mu = clamp(dot(NORMAL, VIEW), 0.0, 1.0);   // 1 en el centro, 0 en el borde
	vec3 hot = vec3(1.0, 0.75, 0.32);
	vec3 warm = vec3(0.95, 0.32, 0.04);
	vec3 col = mix(warm, hot, pow(mu, 0.6));
	col *= 0.45 + 0.9 * g * g + 0.2 * big;  // granos más marcados
	col *= 1.0 - spots * 0.75;
	col = mix(vec3(0.6, 0.12, 0.02), col, smoothstep(0.0, 0.35, mu));  // borde rojizo
	ALBEDO = col * intensidad * (0.95 + 0.05 * sin(TIME * 0.7));  // late muy suave
}
