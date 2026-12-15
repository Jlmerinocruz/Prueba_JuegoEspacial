// Corona del Sol: un resplandor suave alrededor, con rayitos que se mueven despacio.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float radio_sol = 0.38;   // tamaño del sol dentro del cuadro (0.5 = borde)
uniform vec3 color : source_color = vec3(1.0, 0.6, 0.25);
uniform float intensidad = 0.9;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void vertex() {
	// Siempre de frente a la cámara.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV - 0.5;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	float rays = 0.0;
	for (int i = 0; i < 6; i++) {
		float k = float(i) + 1.0;
		rays += sin(a * (5.0 + k * 3.0) + TIME * 0.05 * k + hash(k) * 6.28) * 0.5 + 0.5;
	}
	rays /= 6.0;
	float glow = exp(-(r - radio_sol) * 9.0) * smoothstep(radio_sol - 0.01, radio_sol + 0.02, r);
	glow *= 0.6 + 0.5 * rays;
	glow *= smoothstep(0.5, 0.35, r);
	ALBEDO = color * glow * intensidad;
}
