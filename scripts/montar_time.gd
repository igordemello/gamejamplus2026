extends CanvasLayer

# tela do começo do endless: as cartas do baralho na mesa pra escolher o time. roda com o jogo pausado
# e avisa no sinal pronto, com os nomes das cartas escolhidas

signal pronto(nomes: Array)
# o "Como funciona?" no canto: o endless abre o guia
signal ajuda

const CartaTime = preload("res://scripts/carta_time.gd")
const PAPEL = Color(0.86, 0.84, 0.76)
# espaços do time embaixo: lado de cada um e distância entre eles
const ESPACO = 80.0
const PASSO = 96.0

@export var tamanho_time: int = 5

var vagas: Array = []
# as marcadas, na ordem dos espaços do time
var escolhidas: Array = []
# ícone voando da carta até o espaço dele: {vaga, de, t}
var voos: Array = []
# faíscas e almas, quadradinhos desenhados à mão: {p, v, vida, cor, tam, atras, gravidade, atrito}
var particulas: Array = []
# anel que abre em volta da carta escolhida: {p, vida, cor}
var aneis: Array = []
var pulo_espaco: Array = []
var tremida_espacos: float = 0.0
# tremida da tela toda (offset da camada)
var tremida: float = 0.0
var tempo: float = 0.0
var saindo: bool = false

func _ready() -> void:
	%comecar.pressed.connect(comecar)
	%como_funciona.pressed.connect(ajuda.emit)
	%time.draw.connect(desenhar_time)
	$atras.draw.connect(desenhar_particulas.bind($atras, true))
	$frente.draw.connect(desenhar_frente)

func abrir(cartas: Array, ja_escolhidas: Array, recorde: int) -> void:
	%subtitulo.text = "Escolha %d fantasmas: só eles vão estar na loja.   Recorde: %s" % [tamanho_time, GameManager.numero(recorde)]
	pulo_espaco.resize(tamanho_time)
	pulo_espaco.fill(0.0)
	for i in cartas.size():
		var vaga = CartaTime.new()
		vaga.montar(cartas[i], 0.25 + i * 0.07)
		%cartas.add_child(vaga)
		vaga.clicada.connect(escolher.bind(vaga))
		vagas.append(vaga)
		# Jogar de novo: o time da última vez já vem marcado
		if cartas[i].name in ja_escolhidas:
			vaga.marcada = true
			escolhidas.append(vaga)
	# Duas fileiras, com a última centralizada.
	var colunas = ceili(vagas.size() / 2.0)
	%cartas.custom_minimum_size.x = colunas * vagas[0].custom_minimum_size.x + (colunas - 1) * %cartas.get_theme_constant("h_separation")
	atualizar()
	show()
	# o título cai quicando e o resto aparece depois
	$titulo.position.y = -120.0
	create_tween().tween_property($titulo, "position:y", 25.0, 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	for no in [%subtitulo, %time, %comecar, %como_funciona]:
		no.modulate.a = 0.0
		create_tween().tween_property(no, "modulate:a", 1.0, 0.4).set_delay(0.5)

func escolher(vaga) -> void:
	if saindo:
		return
	if vaga.marcada:
		var i = escolhidas.find(vaga)
		poeira(centro_espaco(i))
		escolhidas.erase(vaga)
		vaga.marcar(false)
		GameManager.som.tocar_ui("hover_carta")
	elif escolhidas.size() >= tamanho_time:
		# time cheio: a carta diz não e os espaços chacoalham vermelhos
		vaga.negar()
		tremida_espacos = 1.0
		var tween = create_tween()
		tween.tween_property(%subtitulo, "modulate", Color(1, 0.3, 0.3), 0.05)
		tween.tween_property(%subtitulo, "modulate", Color.WHITE, 0.4)
		return
	else:
		escolhidas.append(vaga)
		vaga.marcar(true)
		var de = vaga.centro()
		explodir(de, vaga.cor, 24)
		aneis.append({"p": de, "vida": 0.0, "cor": vaga.cor})
		voos.append({"vaga": vaga, "de": de, "t": 0.0})
		tremida = 0.5
		GameManager.som.tocar_ui("carta_pegar")
		if escolhidas.size() == tamanho_time:
			time_fechou()
	atualizar()

# a quinta entrou: as do time pulam em fila e o Começar estufa
func time_fechou() -> void:
	GameManager.som.tocar_ui("carta_liberada")
	for i in escolhidas.size():
		escolhidas[i].pular(0.15 + i * 0.07)
	%comecar.pivot_offset = %comecar.size / 2.0
	%comecar.scale = Vector2.ONE * 1.3

func atualizar() -> void:
	var cheio = escolhidas.size() == tamanho_time
	for vaga in vagas:
		vaga.apagada = cheio and not vaga.marcada
	%comecar.disabled = not cheio
	%comecar.text = "Começar (%d/%d)" % [escolhidas.size(), tamanho_time]

func comecar() -> void:
	if saindo or escolhidas.size() != tamanho_time:
		return
	saindo = true
	GameManager.som.tocar_ui("vush")
	tremida = 1.2
	for i in vagas.size():
		vagas[i].sair(i * 0.03)
	var tween = create_tween().set_parallel()
	for no in [$fundo, $titulo, %subtitulo, %time, %comecar, %como_funciona]:
		tween.tween_property(no, "modulate:a", 0.0, 0.5).set_delay(0.3)
	tween.chain().tween_callback(acabar)

func acabar() -> void:
	hide()
	offset = Vector2.ZERO
	pronto.emit(escolhidas.map(func(v): return v.nome))

# montando o time, o Esc não abre a pausa (que despausaria o jogo por baixo)
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:
		return
	var dt = minf(delta, 0.05)
	tempo += dt
	var tela = get_viewport().get_visible_rect().size
	# almas subindo devagar no fundo
	if randf() < dt * 14.0:
		particulas.append({"p": Vector2(randf() * tela.x, tela.y + 10.0), "v": Vector2(randf_range(-10.0, 10.0), randf_range(-40.0, -90.0)),
			"vida": randf_range(5.0, 9.0), "cor": Color(PAPEL, randf_range(0.08, 0.2)), "tam": randf_range(3.0, 7.0), "atras": true, "gravidade": 0.0, "atrito": 0.0})
	for p in particulas:
		p.v = p.v * exp(-p.atrito * dt) + Vector2(sin(tempo * 2.0 + p.tam) * 6.0 * dt, p.gravidade * dt)
		p.p += p.v * dt
		p.vida -= dt
	particulas = particulas.filter(func(p): return p.vida > 0.0)
	for a in aneis:
		a.vida += dt
	aneis = aneis.filter(func(a): return a.vida < 0.5)

	# ícones voando em arco até o espaço do time
	for voo in voos.duplicate():
		voo.t += dt / 0.45
		var i = escolhidas.find(voo.vaga)
		if i == -1:
			voos.erase(voo)
		elif voo.t >= 1.0:
			voos.erase(voo)
			pulo_espaco[i] = 1.0
			explodir(centro_espaco(i), voo.vaga.cor, 12)
			GameManager.som.tocar_ui("hover_ui")
	for i in pulo_espaco.size():
		pulo_espaco[i] = move_toward(pulo_espaco[i], 0.0, dt * 3.0)
	tremida_espacos = move_toward(tremida_espacos, 0.0, dt * 2.5)

	# Começar respirando quando o time fechou
	%comecar.pivot_offset = %comecar.size / 2.0
	var alvo = 1.0 + (0.05 * sin(tempo * 6.0) if escolhidas.size() == tamanho_time and not saindo else 0.0)
	%comecar.scale = %comecar.scale.lerp(Vector2.ONE * alvo, minf(dt * 10.0, 1.0))
	tremida = move_toward(tremida, 0.0, dt * 3.0)
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * tremida * 10.0
	$atras.queue_redraw()
	$frente.queue_redraw()
	%time.queue_redraw()

func explodir(onde: Vector2, cor: Color, quantas: int) -> void:
	for i in quantas:
		particulas.append({"p": onde, "v": Vector2.from_angle(randf() * TAU) * randf_range(150.0, 520.0), "vida": randf_range(0.4, 0.8),
			"cor": cor.lightened(randf_range(0.2, 0.7)), "tam": randf_range(4.0, 9.0), "atras": false, "gravidade": 600.0, "atrito": 3.0})

# o fantasma sai do espaço numa nuvenzinha
func poeira(onde: Vector2) -> void:
	for i in 10:
		particulas.append({"p": onde, "v": Vector2.from_angle(randf() * TAU) * randf_range(40.0, 140.0), "vida": randf_range(0.3, 0.6),
			"cor": Color(PAPEL, 0.6), "tam": randf_range(6.0, 12.0), "atras": false, "gravidade": -80.0, "atrito": 4.0})

func centro_espaco(i: int) -> Vector2:
	return %time.global_position + Vector2(i * PASSO + ESPACO / 2.0, ESPACO / 2.0)

func voando(vaga) -> bool:
	return voos.any(func(v): return v.vaga == vaga)

func desenhar_particulas(no: Control, atras: bool) -> void:
	for p in particulas:
		if p.atras == atras:
			var cor: Color = p.cor
			cor.a *= minf(p.vida / 0.5, 1.0)
			no.draw_rect(Rect2((p.p - Vector2.ONE * p.tam / 2.0).round(), Vector2.ONE * round(p.tam)), cor)

func desenhar_frente() -> void:
	desenhar_particulas($frente, false)
	for a in aneis:
		var k = a.vida / 0.5
		$frente.draw_arc(a.p, lerpf(60.0, 240.0, ease(k, 0.4)), 0.0, TAU, 48, Color(a.cor.lightened(0.4), 1.0 - k), lerpf(12.0, 2.0, k))
	for voo in voos:
		var i = escolhidas.find(voo.vaga)
		if i == -1:
			continue
		# curva por cima (bezier de 3 pontos), girando e encolhendo até o tamanho do espaço
		var ate = centro_espaco(i)
		var meio = (voo.de + ate) / 2.0 + Vector2(0.0, -260.0)
		var t = smoothstep(0.0, 1.0, voo.t)
		var onde = voo.de.lerp(meio, t).lerp(meio.lerp(ate, t), t)
		desenhar_icone($frente, voo.vaga.icone, onde, lerpf(110.0, 62.0, t), t * TAU)

func desenhar_time() -> void:
	var tremor = sin(tempo * 50.0) * tremida_espacos * 8.0
	var cheio = escolhidas.size() == tamanho_time
	for i in tamanho_time:
		var r = Rect2(i * PASSO + tremor, 0.0, ESPACO, ESPACO).grow(pulo_espaco[i] * 8.0)
		%time.draw_rect(r, Color(0.05, 0.04, 0.06, 0.92))
		var vaga = escolhidas[i] if i < escolhidas.size() else null
		if vaga and not voando(vaga):
			var brilho = 0.3 + pulo_espaco[i] * 0.5 + (0.15 + 0.15 * sin(tempo * 6.0 - i * 0.6) if cheio else 0.0)
			%time.draw_rect(r, vaga.cor.lightened(brilho), false, 4.0)
			desenhar_icone(%time, vaga.icone, r.get_center(), 62.0 * (1.0 + pulo_espaco[i] * 0.3))
		else:
			# vazio: borda tracejada apagada (vermelha quando tentou pôr o sexto)
			var cor = Color(PAPEL, 0.35).lerp(Color(1, 0.3, 0.3, 0.9), tremida_espacos)
			var cantos = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			for c in 4:
				%time.draw_dashed_line(cantos[c], cantos[(c + 1) % 4], cor, 3.0, 8.0)

func desenhar_icone(no: Control, textura: Texture2D, onde: Vector2, lado: float, giro: float = 0.0) -> void:
	var tamanho = textura.get_size() * (lado / maxf(textura.get_width(), textura.get_height()))
	no.draw_set_transform(onde, giro)
	no.draw_texture_rect(textura, Rect2(-tamanho / 2.0, tamanho), false)
	no.draw_set_transform(Vector2.ZERO)
