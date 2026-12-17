// El brillo de la atmósfera sobre el borde del planeta: una capa delgada de aire que
// se ilumina donde le da el Sol (azul arriba, naranja en el amanecer) y es negra de noche.
// Va en una esfera un poco más grande que el planeta y se suma encima.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

uniform float radio_planeta = 6300.0;
uniform float alto_aire = 45.0;          // qué tan gruesa se ve la capa de aire (metros)
uniform vec3 color_dia : source_color = vec3(0.45, 0.62, 1.0);
uniform vec3 color_ocaso : source_color = vec3(1.0, 0.5, 0.25);
uniform vec3 dir_sol = vec3(1.0, 0.0, 0.0);  // hacia dónde está el Sol
uniform float intensidad = 1.0;

void fragment() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 ro = CAMERA_POSITION_WORLD - center;
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rd = normalize(wpos - CAMERA_POSITION_WORLD);
	// Punto del rayo más cercano al centro del planeta.
	float tc = -dot(ro, rd);
	vec3 closest = ro + rd * tc;
	float h = length(closest);
	float glow = 0.0;
	if (h > radio_planeta || tc < 0.0) {
		// El rayo pasa por encima del planeta: atraviesa el aire más denso cerca del borde.
		glow = exp(-(h - radio_planeta) / alto_aire);
	} else {
		// El rayo choca con el planeta: un poquito de aire delante de él.
		float t_hit = tc - sqrt(radio_planeta * radio_planeta - h * h);
		vec3 hit = ro + rd * t_hit;
		float graze = 1.0 - abs(dot(normalize(hit), -rd));
		glow = pow(graze, 6.0) * 0.6;
		closest = hit;
	}
	vec3 up = normalize(closest);
	float sun = dot(up, normalize(dir_sol));
	float lit = smoothstep(-0.25, 0.2, sun);
	vec3 col = mix(color_ocaso, color_dia, smoothstep(-0.05, 0.4, sun));
	// Hacia el Sol la luz se dispersa más fuerte (como un halo).
	float forward = pow(max(dot(rd, normalize(dir_sol)), 0.0), 8.0);
	ALBEDO = col * glow * lit * intensidad * (1.0 + forward * 2.0);
}
