shader_type canvas_item;

// O asfalto do hospital: a noite (o CanvasModulate roxo) e o pós (que soma roxo nos escuros)
// deixavam o cinza roxo. Aqui ele sai tingido pro lado contrário e chega na tela cinza.
// A luz bate no cinza de verdade, sem o tom, senão a luz da porta fica verde.
uniform vec3 tom = vec3(1.15, 1.5, 0.75);

void fragment() {
	COLOR.rgb *= tom;
}

void light() {
	LIGHT = vec4(COLOR.rgb / tom * LIGHT_COLOR.rgb * LIGHT_ENERGY, LIGHT_COLOR.a);
}
