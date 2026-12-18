extends Control

const CADEADO = preload("res://assets/UI/cadeado2.png")
# as habilidades trancadas se pagam com moedas de morte
const MOEDA_MORTE = preload("res://assets/UI/moeda_morte.png")
const PAPEL = Color(0.86, 0.84, 0.76)
const VERMELHO = Color(0.9, 0.25, 0.2)

@export var tempo_lento: float = 0.25
@export var raio_icone: float = 34.0
@export var distancia_icones: float = 120.0
@export var espaco_icones: float = 92.0
# segurando numa ação trancada, quanto tempo (real) até encher e liberar
@export var tempo_compra: float = 0.9
# a recarga escrita no ícone e o preço da trancada
@export var tamanho_fonte: int = 26

@onready var painel_descricao: PanelContainer = $painel_descricao
@onready var titulo: Label = $painel_descricao/textos/titulo
@onready var descricao: Label = $painel_descricao/textos/descricao
@onready var area_jogo: Control = $"../area_jogo"

# um clique no fantasma abre e o menu fica aberto; clique numa ação usa, clique fora fecha.
# ação trancada: segurar o clique em cima dela enche e libera
var fantasma: Fantasma
# o mouse na tela: o menu segue o fantasma, então a ação embaixo dele muda mesmo com o mouse parado
var mouse_tela: Vector2 = Vector2.ZERO
# a ação trancada em que o clique está segurando (null solto)
var segurando: Acao
# onde apertou, em relação ao fantasma (no mundo): se ele andar ou a câmera mexer, o menu vai junto
var desvio: Vector2 = Vector2.ZERO
# -1 = ícones em cima, 1 = embaixo (quando o fantasma está colado no topo da tela)
var sentido: float = -1.0
# perto da borda da tela os ícones andam de lado pra caber
var deslocamento: float = 0.0
# 0 → 1 quando abre: os ícones saltam pra fora a partir do clique
var abertura: float = 1.0
# tamanho de cada ícone (cresce quando o mouse entra) e o anel que pisca nessa hora
var realce: Array[float] = []
var piscada: Array[float] = []
var escolhida_antes: Acao
# ação trancada: o quanto encheu segurando (0 a 1) e a tremida do "sem sustos" (1 a 0)
var carga: Array[float] = []
var tremor: Array[float] = []
var passo_carga: int = 0
# clarão do ícone que acabou de liberar
var flash: float = 0.0
var indice_flash: int = -1
var brilhando: bool = false
# metades do cadeado e faíscas da compra: {pos, vel, giro, ang, vida, metade (-1 ou 1; 0 = faísca)}
var pedacos: Array = []
var tempo: float = 0.0

func abrir(f: Fantasma, onde: Vector2) -> void:
	fantasma = f
	fantasma.selecionado = true
	desvio = get_viewport().get_canvas_transform().affine_inverse() * onde - f.global_position
	mouse_tela = onde
	segurando = null
	# em cima precisa caber os ícones, o preço das trancadas e a descrição
	sentido = -1.0 if onde.y > distancia_icones + raio_icone + 220 else 1.0
	acompanhar()
	GameManager.mudar_tempo(tempo_lento, 0.15)
	for lista in [realce, piscada, carga, tremor]:
		lista.resize(f.acoes.size())
		lista.fill(0.0)
	realce.fill(1.0)
	escolhida_antes = null
	flash = 0.0
	pedacos.clear()
	abertura = 0.0
	var tween = create_tween().set_ignore_time_scale()
	tween.tween_property(self, "abertura", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	show()

# usa a ação (a trancada não roda: o executar dá o "não")
func usar(acao: Acao) -> void:
	var quem = fantasma
	# fecha antes: fechar devolve o tempo, e uma ação com mira deixa ele lento de novo
	fechar()
	if is_instance_valid(quem):
		quem.executar(acao)

func fechar() -> void:
	if is_instance_valid(fantasma):
		fantasma.selecionado = false
		if brilhando:
			fantasma.material_fantasma.set_shader_parameter("brilho", 0.0)
	brilhando = false
	fantasma = null
	segurando = null
	GameManager.mudar_tempo(1.0, 0.1)
	hide()

func _input(event: InputEvent) -> void:
	if fantasma == null:
		return
	if event is InputEventMouse:
		mouse_tela = event.position
	if event.is_action_pressed("ui_cancel") or area_jogo.cancelou_com_direito(event):
		fechar()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not event.pressed:
		segurando = null
		return
	var acao = acao_no_mouse()
	if acao:
		get_viewport().set_input_as_handled()
		if fantasma.liberada(acao):
			usar(acao)
		else:
			segurando = acao
			if GameManager.moedas_morte < fantasma.preco(acao):
				tocar("hover_ui", 0.5)
				GameManager.house.ui.sem_moedas(true)
		return
	# fora dos ícones fecha. no mundo, o clique só fecha (não abre a ficha de quem estiver embaixo),
	# a não ser que seja em outro fantasma: aí a area_jogo já abre o menu dele
	var quem = fantasma
	var outro = area_jogo.fantasma_sob_mouse()
	fechar()
	if get_viewport().gui_get_hovered_control() == area_jogo and (outro == null or outro == quem):
		get_viewport().set_input_as_handled()

# saiu da casa (voltou pro menu) no meio da câmera lenta: o tempo volta ao normal
func _exit_tree() -> void:
	GameManager.tempo_normal()

# o menu fica em cima do fantasma (na tela), e os ícones de lado o bastante pra caber na tela
func acompanhar() -> void:
	position = get_viewport().get_canvas_transform() * (fantasma.global_position + desvio)
	var meia = (fantasma.acoes.size() - 1) / 2.0 * espaco_icones + raio_icone + 8.0
	deslocamento = clampf(position.x, meia, get_viewport_rect().size.x - meia) - position.x

func _process(delta: float) -> void:
	if fantasma == null:
		return
	if not is_instance_valid(fantasma):
		fechar()
		return
	acompanhar()

	var acao = acao_no_mouse()
	# delta sem a câmera lenta, senão o realce fica arrastado
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	tempo += real
	if acao != escolhida_antes:
		passo_carga = 0
	for i in realce.size():
		var dela = fantasma.acoes[i] == acao
		realce[i] = lerpf(realce[i], 1.25 if dela else 1.0, minf(20.0 * real, 1.0))
		piscada[i] = maxf(piscada[i] - 4.0 * real, 0.0)
		tremor[i] = maxf(tremor[i] - 2.5 * real, 0.0)
		if dela and acao != escolhida_antes:
			piscada[i] = 1.0
		if dela and segurando == acao and not fantasma.liberada(acao):
			segurar_trancada(i, real)
		else:
			carga[i] = maxf(carga[i] - 3.0 * real, 0.0)
	escolhida_antes = acao

	flash = maxf(flash - 3.0 * real, 0.0)
	for p in pedacos:
		p.vel += Vector2(0, 900.0 * real)
		p.pos += p.vel * real
		p.ang += p.giro * real
		p.vida -= 1.6 * real
	pedacos = pedacos.filter(func(p): return p.vida > 0.0)
	# o fantasma vai ficando branco enquanto enche
	var brilho = maxf(carga.max() * 0.5, flash)
	if brilho > 0.0 or brilhando:
		fantasma.material_fantasma.set_shader_parameter("brilho", brilho)
	brilhando = brilho > 0.0

	painel_descricao.visible = acao != null
	if acao:
		titulo.text = acao.nome
		descricao.text = acao.descricao
		if acao.propriedade_medo != &"":
			descricao.text += "\nMedo " + acao.texto_medo(fantasma)
		if acao.em_grupo:
			descricao.text += "\nMais gente, mais medo!"
		if not fantasma.liberada(acao):
			var falta = fantasma.preco(acao) - GameManager.moedas_morte
			if falta <= 0:
				descricao.text += "\nSegure o clique pra liberar!"
			else:
				descricao.text += "\nFalta%s %s moeda%s de morte" % ["m" if falta > 1 else "", GameManager.numero(falta), "s" if falta > 1 else ""]
		# com ação trancada em cima dos ícones, o preço precisa de espaço
		var folga = 48 if sentido < 0 and fantasma.acoes.any(func(a): return not fantasma.liberada(a)) else 0
		var borda = (distancia_icones + raio_icone + 14 + folga) * sentido
		painel_descricao.reset_size()
		var tamanho = painel_descricao.size
		var onde = Vector2(deslocamento - tamanho.x / 2, borda - tamanho.y if sentido < 0 else borda)
		# nunca sai da tela
		var tela = get_viewport_rect().size
		painel_descricao.position = Vector2(
			clampf(position.x + onde.x, 8.0, tela.x - 8.0 - tamanho.x),
			clampf(position.y + onde.y, 8.0, tela.y - 8.0 - tamanho.y)) - position
	queue_redraw()

# segurando o clique numa ação trancada: com moedas de morte, enche de baixo pra cima e libera; sem, treme e não deixa
func segurar_trancada(i: int, real: float) -> void:
	var acao = fantasma.acoes[i]
	if GameManager.moedas_morte < fantasma.preco(acao):
		carga[i] = 0.0
		# a tremida repete enquanto segurar (o "não" toca no clique)
		if tremor[i] <= 0.0:
			tremor[i] = 1.0
		return
	carga[i] += real / tempo_compra
	# tique cada vez mais agudo enquanto enche
	var passo = int(carga[i] * 5.0)
	if passo > passo_carga:
		tocar("hover_ui", 0.9 + 0.2 * passo)
	passo_carga = passo
	if carga[i] >= 1.0:
		liberar(i)

func liberar(i: int) -> void:
	var acao = fantasma.acoes[i]
	carga[i] = 0.0
	realce[i] = 1.8
	piscada[i] = 1.0
	flash = 1.0
	indice_flash = i
	fantasma.comprar(acao)
	# o cadeado parte em dois e voam faíscas
	var c = centro_icone(i)
	for lado in [-1, 1]:
		pedacos.append({"pos": c, "vel": Vector2(lado * 170, -280), "giro": lado * 9.0, "ang": 0.0, "vida": 1.0, "metade": lado})
	for k in 12:
		var direcao = Vector2.from_angle(TAU * k / 12.0 + randf() * 0.4)
		pedacos.append({"pos": c + direcao * raio_icone, "vel": direcao * randf_range(220, 400), "giro": 0.0, "ang": 0.0, "vida": randf_range(0.5, 0.9), "metade": 0})

func tocar(nome: String, tom: float) -> void:
	var som = GameManager.som.tocar_ui(nome)
	if som:
		som.pitch_scale = tom

func centro_icone(i: int) -> Vector2:
	var n = fantasma.acoes.size()
	return Vector2((i - (n - 1) / 2.0) * espaco_icones + deslocamento, distancia_icones * sentido)

# a ação com o ícone embaixo do mouse (o ícone que cresceu conta: tem uma folguinha)
func acao_no_mouse() -> Acao:
	if fantasma == null:
		return null
	var mouse = mouse_tela - position
	for i in fantasma.acoes.size():
		if mouse.distance_to(centro_icone(i)) <= raio_icone * 1.15:
			return fantasma.acoes[i]
	return null

func _draw() -> void:
	if fantasma == null:
		return
	var escolhida = acao_no_mouse()
	var fonte = get_theme_default_font()

	for i in fantasma.acoes.size():
		var acao = fantasma.acoes[i]
		var c = centro_icone(i) * abertura
		var r = raio_icone * abertura * realce[i]
		if not fantasma.liberada(acao):
			desenhar_trancada(i, c, r, fonte)
			continue
		var falta = fantasma.recarga_restante.get(acao, 0.0)

		draw_circle(c, r, Color(0, 0, 0, 0.6), true, -1.0, true)
		if acao.icone:
			# cabe no círculo sem esticar
			var t = acao.icone.get_size()
			var tam = t * (r * 1.4 / maxf(t.x, t.y))
			draw_texture_rect(acao.icone, Rect2(c - tam / 2, tam), false, Color.WHITE if falta <= 0.0 else Color(0.35, 0.35, 0.4))

		# anel: completo quando pronta, vai fechando conforme a recarga acaba
		draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.2), 2.0, true)
		var progresso = 1.0 - falta / acao.recarga
		draw_arc(c, r, -PI / 2, -PI / 2 + TAU * progresso, 48, Color.WHITE, 3.0 if acao == escolhida else 2.0, true)
		if falta > 0.0:
			draw_string(fonte, c + Vector2(-r, 9), str(ceili(falta)), HORIZONTAL_ALIGNMENT_CENTER, r * 2, tamanho_fonte)
		# acabou de liberar: clarão branco e um anel grande abrindo
		if i == indice_flash and flash > 0.0:
			draw_circle(c, r, Color(1, 1, 1, flash * 0.8), true, -1.0, true)
			draw_arc(c, r * (1.0 + (1.0 - flash) * 1.4), 0, TAU, 48, Color(1, 1, 1, flash), 5.0, true)
		# anel que abre e some quando o mouse entra no ícone
		if piscada[i] > 0.0:
			draw_arc(c, r * (1.0 + (1.0 - piscada[i]) * 0.5), 0, TAU, 48, Color(1, 1, 1, piscada[i]), 3.0, true)

	for p in pedacos:
		var alfa = clampf(p.vida * 2.0, 0.0, 1.0)
		if p.metade == 0:
			draw_rect(Rect2(p.pos - Vector2(3, 3), Vector2(6, 6)), Color(PAPEL, alfa))
			continue
		var lado = raio_icone * 1.2
		draw_set_transform(p.pos, p.ang)
		var esquerda = p.metade < 0
		draw_texture_rect_region(CADEADO, Rect2(-lado / 2 if esquerda else 0.0, -lado / 2, lado / 2, lado), Rect2(0 if esquerda else 16, 0, 16, 32), Color(1, 1, 1, alfa))
	draw_set_transform_matrix(Transform2D.IDENTITY)

# cadeado no ícone e o preço em cima. segurando, enche de baixo pra cima, treme, o cadeado chacoalha
# e o preço cresce; sem moedas de morte, o preço fica vermelho e tudo balança de um lado pro outro
func desenhar_trancada(i: int, c: Vector2, r: float, fonte: Font) -> void:
	var acao = fantasma.acoes[i]
	var k = carga[i]
	var pode = GameManager.moedas_morte >= fantasma.preco(acao)
	c += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * k * 4.0 + Vector2(sin(tempo * 60.0) * tremor[i] * 7.0, 0.0)
	r *= 1.0 + 0.15 * k

	draw_circle(c, r, Color(0, 0, 0, 0.75), true, -1.0, true)
	if acao.icone:
		var t = acao.icone.get_size()
		var tam = t * (r * 1.4 / maxf(t.x, t.y))
		draw_texture_rect(acao.icone, Rect2(c - tam / 2, tam), false, Color(1, 1, 1, 0.15))
	if k > 0.02:
		# o pedaço do círculo abaixo da linha da carga: o arco de um lado da linha até o outro, por baixo
		var a = asin(1.0 - 2.0 * minf(k, 1.0))
		var pontos = PackedVector2Array()
		for j in 25:
			pontos.append(c + Vector2.from_angle(lerpf(a, PI - a, j / 24.0)) * r)
		draw_colored_polygon(pontos, Color(PAPEL, 0.55))
		draw_line(pontos[0], pontos[-1], Color.WHITE, 2.0, true)
	var lado = r * 1.2
	draw_set_transform(c, sin(tempo * 40.0) * 0.15 * k)
	draw_texture_rect(CADEADO, Rect2(-lado / 2, -lado / 2, lado, lado), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.25 + 0.75 * k), 2.0 + 2.0 * k, true)

	var texto = GameManager.numero(fantasma.preco(acao))
	var largura = fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte).x
	# a moeda tem 64 px: em 32 fica em pixel inteiro
	var icone = 32.0
	var escala = 1.0 + 0.7 * k + 0.25 * tremor[i]
	var onde = c + Vector2(0, -r - 8 - 14 * escala) + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * k * 2.5
	draw_set_transform(onde, sin(tempo * 30.0) * 0.1 * k, Vector2.ONE * escala)
	var x = -(largura + 4 + icone) / 2
	draw_rect(Rect2(x - 6, -icone / 2 - 4, largura + icone + 16, icone + 6), Color(0.05, 0.04, 0.06, 0.85))
	draw_string(fonte, Vector2(x, 9), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte, PAPEL.lerp(Color.WHITE, k) if pode else VERMELHO)
	draw_texture_rect(MOEDA_MORTE, Rect2(x + largura + 4, -icone / 2 - 2, icone, icone), false, Color.WHITE if pode else Color(1, 0.55, 0.5))
	draw_set_transform_matrix(Transform2D.IDENTITY)
