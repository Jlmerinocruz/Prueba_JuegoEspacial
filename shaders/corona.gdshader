// Va en una esfera gigante alrededor del Sol (vista por dentro): cada pixel mide qué tan
// lejos del borde del Sol está, en ángulo. Así funciona aunque estés pegado al Sol.
// Alrededor del Sol: el resplandor (cromosfera) pegado al borde, llamaradas rojas que
// salen en arcos (protuberancias) y la corona: rayos largos y tenues que se mueven despacio.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, fog_disabled, shadows_disabled;

uniform float radio_sol = 7000.0;
uniform vec3 color : source_color = vec3(1.0, 0.65, 0.3);
uniform float intensidad = 3.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i.x + i.y * 57.0);
	float b = hash(i.x + 1.0 + i.y * 57.0);
	float c = hash(i.x + (i.y + 1.0) * 57.0);
	float d = hash(i.x + 1.0 + (i.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 x) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(x);
		x *= 2.1;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to_c = center - CAMERA_POSITION_WORLD;
	float dist = length(to_c);
	vec3 rd = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
	float ang_sol = asin(clamp(radio_sol / dist, 0.0, 1.0));
	float theta = acos(clamp(dot(rd, to_c / dist), -1.0, 1.0));
	float h = (theta - ang_sol) / ang_sol;   // altura sobre el borde (en "radios" del sol)
	if (h < -0.002) {
		discard;
	}
	// Ángulo alrededor del sol (para los rayos y las protuberancias).
	vec3 ax = normalize(cross(to_c, vec3(0.0, 1.0, 0.0)));
	vec3 ay = cross(ax, to_c / dist);
	float a = atan(dot(rd, ay), dot(rd, ax));
	float t = TIME * 0.02;
	// Corona: rayos que salen del sol (ruido estirado hacia afuera).
	vec2 around = vec2(cos(a), sin(a));
	float streak = fbm(around * 10.0 / (1.0 + h * 0.15) + vec2(t, -t));
	streak = pow(streak, 2.0) * 2.0;
	float corona = exp(-h * 5.0) * (0.4 + streak) * 0.5;
	// Cromosfera: una orilla delgada muy brillante y algo rojiza.
	float chromo = exp(-h * 120.0);
	// Protuberancias: arcos de plasma rojo cerca del borde, que suben y bajan.
	float prom = 0.0;
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		float a0 = hash(fi * 3.7) * 6.2831;
		float da = abs(mod(a - a0 + 3.1416, 6.2831) - 3.1416);
		float height = 0.03 + 0.06 * hash(fi * 9.1) * (0.8 + 0.2 * sin(TIME * 0.1 + fi));
		float width = 0.04 + 0.05 * hash(fi * 1.3);
		// Arco: un semicírculo de "height" de alto y "width" de ancho, deshilachado.
		float arc = abs(length(vec2(da / width, h / height)) - 1.0);
		float n = fbm(vec2(a * 60.0 + fi, h * 80.0 - TIME * 0.05));
		prom += smoothstep(0.35, 0.0, arc + (n - 0.5) * 0.6) * smoothstep(0.0, 0.01, h) * smoothstep(1.2, 0.6, da / width);
	}
	vec3 col = color * corona + vec3(1.0, 0.45, 0.2) * chromo * 3.0 + vec3(1.0, 0.25, 0.1) * prom * 1.5;
	ALBEDO = col * intensidad;
}
