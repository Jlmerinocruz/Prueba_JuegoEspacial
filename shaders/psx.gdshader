// Material estilo PlayStation 1:
// - los vértices "brincan" a una cuadrícula de pantalla de baja resolución (el famoso temblor),
// - opcional: texturas sin corrección de perspectiva (se "doblan" al moverte; viene apagado
//   porque de cerca estira mucho las texturas),
// - texturas pixeladas (sin suavizado) y luz calculada por vértice.
shader_type spatial;
render_mode vertex_lighting, specular_disabled;

uniform sampler2D textura : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform vec4 color : source_color = vec4(1.0);
uniform vec3 brillo : source_color = vec3(0.0);   // color que emite luz propia (pantallas, lámparas)
uniform float intensidad_brillo = 0.0;
uniform float escala_uv = 1.0;      // metros que ocupa una repetición de la textura (si usa_caja)
uniform bool usa_caja = true;       // true: la textura se pega por caras, según el tamaño (no se estira en piezas largas)
uniform vec2 repetir = vec2(1.0);   // cuántas veces se repite la textura (si no usa_caja)
uniform vec2 resolucion_temblor = vec2(480.0, 270.0);  // más alto = tiembla menos
uniform bool texturas_dobladas = false;  // true = efecto PS1 completo (estira las texturas de cerca)

varying vec3 uv_afin;

void vertex() {
	vec2 uv = UV * repetir;
	if (usa_caja) {
		// Elegimos el plano según hacia dónde mira la cara, como una caja forrada de papel.
		vec3 p = VERTEX / escala_uv + 0.5;
		vec3 n = abs(NORMAL);
		uv = n.x > n.y && n.x > n.z ? p.zy : (n.y > n.z ? p.xz : p.xy);
	}
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Lo que está muy cerca de la cámara no tiembla: ahí el temblor se nota feo.
	if (clip.w > 1.5) {
		vec2 grid = resolucion_temblor * 0.5;
		clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	}
	POSITION = clip;
	float w = texturas_dobladas ? clip.w : 1.0;
	uv_afin = vec3(uv * w, w);
}

void fragment() {
	vec2 uv = uv_afin.xy / uv_afin.z;
	vec4 t = texture(textura, uv);
	ALBEDO = t.rgb * color.rgb;
	EMISSION = brillo * intensidad_brillo * t.rgb;
}
