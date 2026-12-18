shader_type canvas_item;

// o texto aparece em blocos de pixel: cada bloco tem um número sorteado e aparece quando o progresso passa dele,
// e a beirada do que está aparecendo fica em brasa (o Jogar do hub se formando, scripts/invocar_texto.gd)

uniform float progresso : hint_range(0.0, 1.0) = 1.0;
// tamanho do bloco, em px do próprio nó
uniform float bloco = 6.0;
uniform float borda = 0.18;
uniform vec4 cor_borda : source_color = vec4(1.0, 0.45, 0.2, 1.0);

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float sorteio(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// vai até 1 - borda: com o progresso em 1 tudo aparece e nada fica em brasa
	float n = sorteio(floor(local / bloco)) * (1.0 - borda);
	float aparece = step(n, progresso);
	float brasa = step(progresso - borda, n) * aparece;
	COLOR.rgb = mix(COLOR.rgb, cor_borda.rgb, brasa);
	COLOR.a *= aparece;
}
