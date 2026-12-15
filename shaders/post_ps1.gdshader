// Filtro de pantalla: pocos colores con tramado (dithering), como las consolas viejas.
shader_type canvas_item;

uniform sampler2D pantalla : hint_screen_texture, filter_nearest;
uniform float niveles = 24.0;   // tonos por color: menos = más "retro"

const float bayer[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec3 c = texture(pantalla, SCREEN_UV).rgb;
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float d = (bayer[p.y * 4 + p.x] + 0.5) / 16.0 - 0.5;
	c = floor(c * niveles + d + 0.5) / niveles;
	COLOR = vec4(c, 1.0);
}
