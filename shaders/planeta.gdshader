// Planeta gigante gaseoso: franjas de nubes con remolinos y una gran mancha.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 color_claro : source_color = vec3(0.86, 0.78, 0.64);
uniform vec3 color_oscuro : source_color = vec3(0.58, 0.34, 0.18);
uniform vec3 color_mancha : source_color = vec3(0.66, 0.24, 0.13);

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
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
	               mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
	               mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 x) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(x);
		x *= 2.1;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	p = normalize(VERTEX);
}

// Gira el punto alrededor del eje del planeta.
vec3 spin(vec3 q, float a) {
	return vec3(q.x * cos(a) - q.z * sin(a), q.y, q.x * sin(a) + q.z * cos(a));
}

void fragment() {
	// Cada franja de nubes corre a su propia velocidad (unas hacia un lado, otras al otro),
	// como en el Júpiter de verdad: así se ve que la atmósfera se mueve.
	float flow = TIME * (0.004 + 0.006 * sin(p.y * 26.0));
	vec3 q = spin(p, TIME * 0.003 + flow);
	float n = fbm(q * vec3(3.0, 12.0, 3.0) + vec3(0.0, 0.0, TIME * 0.01));
	float lat = p.y + (n - 0.5) * 0.08;
	float bands = sin(lat * 26.0) * 0.5 + 0.5;
	float fine = sin(lat * 71.0 + n * 6.0) * 0.5 + 0.5;
	vec3 col = mix(color_claro, color_oscuro, bands * 0.85);
	col = mix(col, color_claro * 1.03, fine * 0.3);

	vec3 spot = spin(normalize(vec3(0.55, -0.35, -0.75)), -TIME * 0.003);
	float sd = length((p - spot) * vec3(1.0, 2.2, 1.0));
	col = mix(col, color_mancha, smoothstep(0.2, 0.1, sd + (n - 0.5) * 0.08));

	ALBEDO = col * 0.7;
	ROUGHNESS = 1.0;
	RIM = 0.15;
	RIM_TINT = 0.2;
}
