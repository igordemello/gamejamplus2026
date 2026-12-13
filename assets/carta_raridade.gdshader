shader_type canvas_item;

// a raridade da carta, por cima do fundo, cada tier mais assombrado:
// 1 papel velho e manchado; 2 foil perolado assombrado, névoa e linhas respirando;
// 3 foil dourado, sangue escorrendo por cima e veias pulsando no ritmo do coração.
// cada efeito é um uniform; os 3 materiais ficam na card_fantasma.tscn

// bordas escuras e manchas de papel velho
uniform float velhice : hint_range(0.0, 1.0) = 0.0;
// cor da moldura (alfa 0 deixa a moldura preta do desenho)
uniform vec4 cor_moldura : source_color = vec4(0.0);
// as linhas do papel viram veias
uniform vec4 cor_veias : source_color = vec4(1.0);
uniform float veias : hint_range(0.0, 2.0) = 0.0;
// 0: as veias respiram devagar; 1: pulsam como coração (tum-tum)
uniform float batimento : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor_nevoa : source_color = vec4(0.75, 0.85, 0.95, 1.0);
uniform float nevoa : hint_range(0.0, 1.0) = 0.0;
uniform float sangue : hint_range(0.0, 1.0) = 0.0;
// carta brilhante: a moldura e fios subindo pelo papel mudam de cor conforme a carta anda na tela,
// com purpurina e uma faixa de luz passando
uniform float foil : hint_range(0.0, 1.0) = 0.0;
// o foil fica na cor a, com veios da cor b; arco_iris põe o furta-cor por cima (o perolado do tier 2)
uniform vec4 foil_cor_a : source_color = vec4(0.74, 0.86, 0.86, 1.0);
uniform vec4 foil_cor_b : source_color = vec4(0.74, 0.86, 0.86, 1.0);
uniform float arco_iris : hint_range(0.0, 1.0) = 0.0;

float luz(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float aleatorio(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(aleatorio(i), aleatorio(i + vec2(1.0, 0.0)), f.x),
		mix(aleatorio(i + vec2(0.0, 1.0)), aleatorio(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return ruido(p) * 0.55 + ruido(p * 2.1) * 0.3 + ruido(p * 4.3) * 0.15;
}

// a cor do nó (modulate), pra carta escurecer e sumir como as outras
varying vec4 tinta;

void vertex() {
	tinta = COLOR;
}

void fragment() {
	vec2 tamanho = 1.0 / TEXTURE_PIXEL_SIZE;
	vec3 cor = texture(TEXTURE, UV).rgb;

	float l = luz(cor);
	// a moldura é o que é escuro; o resto é papel
	float moldura = 1.0 - smoothstep(0.12, 0.32, l);
	float papel = 1.0 - moldura;
	// em pixels da textura: onde está e a distância até a parte de dentro da moldura (que tem uns 16)
	vec2 px = UV * tamanho;
	float borda = max(min(min(px.x, tamanho.x - px.x), min(px.y, tamanho.y - px.y)) - 16.0, 0.0);
	// as linhas do desenho são mais claras que o papel em volta (precisa de mipmap na textura);
	// perto da moldura a média pega o preto dela, então ali não conta
	float media = luz(textureLod(TEXTURE, UV, 5.0).rgb);
	float longe_da_moldura = smoothstep(30.0, 60.0, borda);
	float linha = smoothstep(0.005, 0.035, l - media) * papel * longe_da_moldura;
	float halo = smoothstep(0.0, 0.02, luz(textureLod(TEXTURE, UV, 2.5).rgb) - media) * papel * longe_da_moldura;
	// respiração lenta ou o tum-tum do coração
	float t = fract(TIME * 1.1);
	float coracao = exp(-t * 12.0) + 0.7 * step(0.22, t) * exp(-(t - 0.22) * 12.0);
	float pulso = mix(0.5 + 0.5 * sin(TIME * 1.3), coracao, batimento);

	// papel velho: bordas escuras e manchas
	float mancha = smoothstep(0.55, 0.75, fbm(UV * vec2(4.0, 5.5) + 3.0));
	cor *= 1.0 - velhice * 0.45 * smoothstep(0.3, 0.75, length((UV - 0.5) * vec2(1.0, 0.8)));
	cor = mix(cor, cor * vec3(0.72, 0.58, 0.45), mancha * velhice * 0.6);

	// moldura na cor do tier, pulsando junto
	cor = mix(cor, cor_moldura.rgb * (0.5 + 1.2 * l) * (0.85 + 0.3 * pulso), moldura * cor_moldura.a);

	// névoa passando, mais densa embaixo e grudada na moldura, e o papel puxando pra cor dela
	cor = mix(cor, cor * cor_nevoa.rgb, nevoa * 0.3);
	float nuvem = fbm(vec2(UV.x * 3.0 - TIME * 0.12, UV.y * 4.0 + TIME * 0.05)) * 0.7 + fbm(vec2(UV.x * 6.0 + TIME * 0.2, UV.y * 5.0)) * 0.3;
	cor = mix(cor, cor_nevoa.rgb, smoothstep(0.4, 0.85, nuvem + (UV.y - 0.5) * 0.4 + exp(-borda / 60.0) * 0.45) * nevoa * 0.55 * papel);

	// veias: as linhas do papel na cor delas, acendendo com o pulso
	cor = mix(cor, cor_veias.rgb * (0.6 + 0.8 * pulso), clamp(linha * veias, 0.0, 1.0));
	cor += cor_veias.rgb * halo * pulso * veias * 0.25;

	// foil: a cor muda com o tempo e com a posição da carta na tela; forte na moldura e, no papel, em fios
	// de ectoplasma subindo devagar; uma faixa de luz passa de tempos em tempos e a purpurina pisca
	if (foil > 0.0) {
		float fase = (UV.x * 1.3 + UV.y * 0.8) * 2.0 + TIME * 0.2 + fbm(UV * 5.0) * 0.6 + SCREEN_UV.x * 3.0 + SCREEN_UV.y * 2.0;
		vec3 perola = mix(foil_cor_a.rgb, foil_cor_b.rgb, pow(0.5 + 0.5 * sin(6.2832 * fase), 4.0)) + arco_iris * 0.17 * cos(6.2832 * (fase + vec3(0.0, 0.33, 0.67)));
		vec2 torcido = UV * 3.0 + vec2(fbm(UV * 2.0 + TIME * 0.05), fbm(UV * 2.0 - TIME * 0.04)) * 1.5;
		float fios = smoothstep(0.5, 0.68, fbm(torcido * vec2(1.0, 1.6) + vec2(0.0, TIME * 0.12)));
		float faixa = 0.5 + 0.5 * sin((UV.x + UV.y) * 14.0 - TIME * 2.0);
		cor = mix(cor, perola * (0.6 + 0.5 * faixa), moldura * foil);
		cor = mix(cor, cor * (0.75 + perola * 0.5), foil * (0.2 + 0.65 * fios) * papel);
		cor += perola * fios * 0.13 * foil * papel;
		float x = UV.x + UV.y * 0.5 - mod((TIME - SCREEN_UV.x * 1.2) * 0.45, 3.0) + 0.6;
		cor += mix(vec3(1.0), perola, 0.5) * exp(-x * x * 90.0) * 0.45 * foil;
		float brilho = aleatorio(floor(px / 4.0));
		cor += perola * step(0.988, brilho) * pow(max(sin(TIME * 3.0 + brilho * 60.0), 0.0), 8.0) * foil * 0.7;
	}

	// sangue: uma poça no topo e gotas escorrendo, com uma gotinha correndo e pingando
	if (sangue > 0.0) {
		float largura = tamanho.x / 16.0;
		float c = floor(px.x / largura);
		float sorteio = aleatorio(vec2(c, 5.0));
		float dx = abs(px.x - (c + 0.3 + 0.4 * aleatorio(vec2(c, 2.0))) * largura);
		float raio = largura * (0.08 + 0.12 * aleatorio(vec2(c, 9.0)));
		float comprimento = tamanho.y * (0.03 + 0.2 * sorteio * sorteio) * sangue;
		float grossura = raio * (1.0 - 0.35 * clamp(px.y / comprimento, 0.0, 1.0));
		float tubo = step(px.y, comprimento) * (1.0 - smoothstep(grossura - 1.5, grossura + 1.5, dx));
		float ponta = 1.0 - smoothstep(raio * 1.15 - 1.5, raio * 1.15 + 1.5, length(vec2(dx, px.y - comprimento)));
		float queda = fract(TIME * (0.12 + 0.1 * sorteio) + sorteio * 7.0);
		float y_gota = queda * (comprimento + tamanho.y * 0.15);
		float gotinha = (1.0 - smoothstep(raio * 0.8 - 1.5, raio * 0.8 + 1.5, length(vec2(dx, (px.y - y_gota) * 0.7)))) * (1.0 - smoothstep(0.75, 1.0, queda));
		float poca = 1.0 - smoothstep(18.0, 30.0 + 14.0 * ruido(vec2(px.x * 0.02, 1.0)), px.y);
		float s = max(max(max(tubo, ponta), gotinha) * step(0.35, sorteio), poca);
		vec3 cor_sangue = vec3(0.32, 0.0, 0.02) + vec3(0.3, 0.03, 0.03) * pulso;
		cor = mix(cor, cor_sangue * (1.0 - 0.5 * clamp(dx / raio, 0.0, 1.0) * (1.0 - poca)), s * 0.93);
	}

	COLOR = vec4(cor, 1.0) * tinta;
}
