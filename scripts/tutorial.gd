extends CanvasLayer

const TEXTURA_SETA = preload("res://assets/UI/seta_tutorial.png")
const ESCALA_SETA = 3.0

@export var objeto_levitavel: Sprite2D

# O tutorial acompanha ações reais da partida. Os passos práticos avançam quando o jogador
# cumpre o objetivo; na revisão pela pausa também é possível navegar pelas explicações.

@onready var texto: Label = %texto
@onready var titulo: Label = %titulo
@onready var estado: Label = %estado
@onready var proximo: Button = %proximo
@onready var pular: Button = %pular
@onready var progresso: ProgressBar = %progresso
@onready var seta: Node2D = $seta

var house
var passos: Array = []
var atual: int = 0
# tempo real (a câmera lenta do menu de ações não atrasa o tutorial)
var tempo: float = 0.0
# controle da tela que pulsa no passo atual
var destaque: CanvasItem
# coisa do mundo que pulsa e leva a seta em cima, resolvida todo quadro pelo "alvo" do passo
var alvo: CanvasItem
# como estava quando o passo começou, pra saber se o jogador já fez
var zoom_inicial: float
var arrastado_inicial: float
var sustos_de_habilidade: int = 0
var concluido: bool = false
var tempo_concluido: float = 0.0
var tempo_confirmacao: float = 0.0
# já abriu a ficha de um convidado neste passo
var viu_lore: bool = false
# o vaso que a seta está mostrando; mantém o mesmo enquanto estiver disponível
var vaso_atual: Node2D
# No começo os exercícios são guiados; pela pausa funciona também como referência.
var do_comeco: bool = false
# quem fica preso no cômodo do vaso até subir de nível, pra não segurar o vaso à toa
var npc_trancado: Npc
var nivel_soltar: int = 0
var sustos_inicial: int = 0
# o painel é de papel. no primeiro passo ele fica no meio da tela, com o resto escurecido, e depois sobe pro topo
const ALTURA_TOPO = 16.0
const ALTURA_MINIMA = 176.0
@onready var painel: PanelContainer = $painel
# escurece o resto da tela no primeiro passo
@onready var fundo: ColorRect = $fundo
# Contador junto da barra de progresso.
@onready var contagem: Label = %contagem
var tween_painel: Tween

# a seta é o último filho: fica por cima do painel, o alvo pode estar logo atrás dele
func _ready() -> void:
	hide()
	pular.pressed.connect(pedir_saida)
	proximo.pressed.connect(avancar)
	seta.draw.connect(desenhar_seta)

func comecar(casa, comeco_da_partida: bool = false) -> void:
	# fase sem tutorial (o hospital): nunca roda, venha o pedido de onde vier
	if not casa.tem_tutorial:
		return
	if rodando():
		return
	house = casa
	do_comeco = comeco_da_partida
	var cam = house.camera
	var baralho = house.ui.get_node("painel_fantasmas/lista")
	var card = baralho.get_node_or_null("card_morcego")
	var texto_carta = "Cada nível de medo dá uma moeda. Arraste a carta do morcego para uma área clara perto dos convidados."
	if card == null:
		card = baralho.get_child(0) if baralho.get_child_count() > 0 else null
		texto_carta = "Cada nível de medo dá uma moeda. Arraste uma carta disponível para uma área clara perto dos convidados."
	passos = [
		{"titulo": "A festa vai acabar!", "texto": "Expulse os convidados e cumpra pelo menos um objetivo. Aprenda jogando, antes do relógio começar.", "botao": "Vamos lá!"},
		{"titulo": "Ganhe uma moeda", "texto": "Segure o botão esquerdo sobre o vaso indicado até alguém subir de nível de medo.",
			"alvo": levitavel_com_gente,
			"trancar": true,
			"aproximar": true,
			"sucesso": "Moeda conquistada! Solte o vaso.",
			"feito": func(): return GameManager.total_sustos > sustos_inicial},
		{"titulo": "Invoque um fantasma", "texto": texto_carta,
			"destaque": card,
			"sucesso": "Fantasma invocado!",
			"feito": func(): return not get_tree().get_nodes_in_group("fantasma").is_empty()},
		{"titulo": "Assuste com uma habilidade", "texto": "Clique no fantasma e use uma habilidade liberada para assustar alguém. Com o morcego, use Bater asas perto dos convidados.",
			"alvo": ultimo_fantasma,
			"aproximar": true,
			"sucesso": "Convidado assustado! Aguarde a recarga para repetir.",
			"feito": func(): return sustos_de_habilidade > 0},
		{"titulo": "Descubra as fraquezas", "texto": "Clique no convidado indicado e depois feche a ficha. Aumentar o medo revela quais tipos de fantasma funcionam melhor.",
			"alvo": marcado_vivo,
			"aproximar": true,
			"sucesso": "Ficha consultada! Veja as dos outros convidados também.",
			"feito": func(): return viu_lore and not house.get_node("lore").aberto},
		{"titulo": "Aumente o medo", "texto": "Pegue vários convidados na área da habilidade para multiplicar o medo. A sanidade (barra menor) reduz o susto. Fantasmas de tier baixo drenam mais sanidade."},
		{"titulo": "Provoque um infarto", "texto": "No nível %d de medo, encha a barra com a fraqueza para matar. Outros tipos fazem fugir. Use moedas de morte para comprar fantasmas fortes ou segure o cadeado para liberar habilidades." % Npc.NIVEL_INFARTO,
			"destaque": house.ui.get_node("contadores/moedas/morte")},
		{"titulo": "Cumpra um objetivo", "texto": "Você precisa esvaziar a casa e cumprir pelo menos um dos objetivos do painel. Mortes também atraem inimigos, que só morrem pela própria fraqueza.",
			"destaque": house.ui.get_node("objetivos"), "abrir_objetivos": true},
		{"titulo": "Controle os convidados", "texto": "Use o ímã, clique num convidado e depois onde quer prendê-lo por %d s. É ótimo para reunir pessoas na área de uma habilidade." % house.ui.poder.tempo_preso,
			"destaque": house.ui.poder},
		{"titulo": "Explore a casa", "texto": "Gire a rodinha do mouse para aproximar. Segure o botão direito e arraste para mover a câmera. Experimente agora.",
			"sucesso": "Câmera sob controle!",
			"feito": func(): return absf(cam.zoom_alvo - zoom_inicial) > 0.01 or cam.arrastado - arrastado_inicial > 100.0},
		{"titulo": "Hora de assombrar", "texto": "Você tem %d min até amanhecer. Use Esc para pausar ou rever o guia em Como jogar. Tudo que conquistou durante o treino já vale!" % int(house.tempo_limite / 60.0), "botao": "Começar"},
	]
	viu_lore = false
	vaso_atual = null
	atual = -1
	show()
	fundo.color.a = 0.6
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	avancar()

func avancar() -> void:
	# Ao trocar de exercício, ninguém deve ficar preso pelo guia.
	soltar_trancado()
	apagar_destaques()
	atual += 1
	if atual >= passos.size():
		terminar()
		return
	var passo = passos[atual]
	titulo.text = passo.titulo
	texto.text = passo.texto
	proximo.text = passo.get("botao", "Continuar")
	proximo.disabled = do_comeco and passo.has("feito")
	estado.text = "Faça a ação para continuar" if passo.has("feito") else ""
	if proximo.disabled:
		proximo.text = "Em andamento"
	tempo_confirmacao = 0.0
	pular.text = "Já sei jogar" if atual == 0 else "Sair do guia"
	destaque = passo.get("destaque")
	concluido = false
	tempo_concluido = 0.0
	viu_lore = false
	sustos_de_habilidade = 0
	sustos_inicial = GameManager.total_sustos
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP if atual == 0 else Control.MOUSE_FILTER_IGNORE
	mostrar_painel()
	zoom_inicial = house.camera.zoom_alvo
	arrastado_inicial = house.camera.arrastado
	# o painel de objetivos se fecha sozinho: no passo dele ele abre de novo
	if passo.get("abrir_objetivos", false):
		house.ui.abrir_objetivos(true)

# cada passo entra caindo e dando um tranco, com um somzinho
func mostrar_painel() -> void:
	GameManager.som.tocar_ui("hover_ui")
	contagem.text = "Tutorial %d/%d" % [atual + 1, passos.size()]
	progresso.max_value = passos.size()
	progresso.value = atual + 1
	var tela = get_viewport().get_visible_rect().size
	var altura = (tela.y - painel.size.y) * 0.4 if atual == 0 else ALTURA_TOPO
	painel.pivot_offset = painel.size / 2.0
	if tween_painel:
		tween_painel.kill()
	tween_painel = create_tween().set_parallel().set_ignore_time_scale()
	painel.scale = Vector2.ONE * 1.25
	tween_painel.tween_property(painel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if atual == 0:
		painel.position.y = altura
	else:
		tween_painel.tween_property(painel, "position:y", altura, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween_painel.tween_property(fundo, "color:a", 0.0, 0.35)

func _process(delta: float) -> void:
	if atual < 0 or atual >= passos.size():
		return
	# A altura mínima do texto varia enquanto o Container organiza as linhas. Encolhe o
	# painel depois desse layout para o retângulo não guardar a altura de um texto antigo.
	var nova_altura = maxf(ALTURA_MINIMA, painel.get_combined_minimum_size().y)
	if not is_equal_approx(painel.size.y, nova_altura):
		painel.size.y = nova_altura
		painel.pivot_offset = painel.size / 2.0
		if atual == 0:
			painel.position.y = (get_viewport().get_visible_rect().size.y - painel.size.y) * 0.4
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	tempo += real
	if tempo_confirmacao > 0.0:
		tempo_confirmacao = maxf(0.0, tempo_confirmacao - real)
		if tempo_confirmacao == 0.0:
			pular.text = "Já sei jogar" if atual == 0 else "Sair do guia"
			estado.text = "Faça a ação para continuar" if passos[atual].has("feito") else ""
	var passo = passos[atual]
	# a ficha do convidado abre por cima: o painel sai da frente enquanto ele lê
	var lore = house.get_node("lore")
	viu_lore = viu_lore or lore.aberto
	painel.visible = not lore.aberto
	if passo.get("abrir_objetivos", false) and house.ui.objetivos_abertos:
		house.ui.restante_objetivos = maxf(house.ui.restante_objetivos, 1.5)
	if passo.has("trancar") and do_comeco and not concluido:
		trancar_quem_assusta()
	if not concluido and tempo_confirmacao == 0.0:
		atualizar_estado(passo)
	var brilho = Color.WHITE.lerp(Color(1.8, 1.8, 1.8), 0.5 + 0.5 * sin(tempo * 6.0))
	if destaque:
		destaque.modulate = brilho
	# o alvo do mundo pode mudar de um quadro pro outro (o fantasma só existe depois do pentagrama)
	var novo = passo["alvo"].call() if passo.has("alvo") else null
	if novo != alvo:
		tirar_brilho(alvo)
		alvo = novo
		# com a câmera do começo o vaso fica lá em cima, embaixo do painel: chega perto dele rapidinho
		if passo.get("aproximar", false) and is_instance_valid(alvo) and not lore.aberto:
			house.camera.aproximar_de(alvo.global_position, 3.0)
	if is_instance_valid(alvo):
		brilho.a = alvo.modulate.a
		alvo.modulate = brilho
	seta.queue_redraw()

	var feito = passo.get("feito")
	if feito and not concluido and feito.call():
		# fez o que o passo pedia: mostra que deu certo e passa sozinho
		concluido = true
		soltar_trancado()
		tempo_confirmacao = 0.0
		pular.text = "Sair do guia"
		proximo.text = "Feito!"
		proximo.disabled = true
		estado.text = passo.sucesso
		GameManager.som.tocar_ui("carta_liberada")
		painel.pivot_offset = painel.size / 2.0
		painel.scale = Vector2.ONE * 1.08
		tween_painel = create_tween().set_ignore_time_scale()
		tween_painel.tween_property(painel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	elif concluido:
		# No exercício do vaso, espere o jogador soltar o botão antes de mudar a instrução.
		if passo.has("trancar") and segurando_vaso():
			return
		tempo_concluido += real
		if tempo_concluido >= 1.1:
			avancar()

func atualizar_estado(passo: Dictionary) -> void:
	if passo.has("trancar"):
		if is_instance_valid(npc_trancado) and segurando_vaso():
			estado.text = "Continue segurando - medo %d%%" % int(npc_trancado.barra_susto)
		elif segurando_vaso():
			estado.text = "Continue segurando até a barra encher"
		else:
			estado.text = "Aguardando seu clique"
	elif atual == 2:
		estado.text = "Solte a carta numa área clara" if get_viewport().gui_is_dragging() else "Moedas de susto: %d" % GameManager.sustos
	elif atual == 3:
		var menu = house.ui.get_node("menu_acoes")
		var mira = house.ui.get_node("area_jogo")
		if is_instance_valid(mira.mira_fantasma):
			estado.text = "Mire no mapa e clique para confirmar"
		elif is_instance_valid(menu.fantasma):
			estado.text = "Clique no ícone de uma habilidade de medo" if indice_habilidade(menu.fantasma) >= 0 else "Feche o menu e aguarde a recarga"
		elif is_instance_valid(alvo) and alvo.scene_file_path == "res://scene/morcego.tscn":
			var falta = alvo.recarga_restante.get(alvo.acoes[0], 0.0)
			var alguem_perto = get_tree().get_nodes_in_group("npc").any(func(n): return alvo.global_position.distance_to(n.global_position) <= alvo.raio_bater_asas and alvo.ve(n.global_position))
			if falta > 0.0:
				estado.text = "Aguarde a recarga de Bater asas (%d s)" % ceili(falta)
			else:
				estado.text = "Agora! Clique no morcego e use Bater asas" if alguem_perto else "Espere alguém entrar no alcance do morcego"
		else:
			estado.text = "Clique no fantasma indicado" if ultimo_fantasma() else "Invoque outro fantasma para continuar"

func segurando_vaso() -> bool:
	return get_tree().get_nodes_in_group("levitavel").any(func(o): return o.segurando)

func registrar_susto_de_habilidade() -> void:
	if rodando():
		sustos_de_habilidade += 1

func indice_habilidade(fantasma: Fantasma) -> int:
	for i in fantasma.acoes.size():
		var acao = fantasma.acoes[i]
		if acao.propriedade_medo != &"" and fantasma.liberada(acao) and fantasma.recarga_restante.get(acao, 0.0) <= 0.0:
			return i
	return -1

func bloqueia_mapa() -> bool:
	return rodando() and (atual == 0 or (painel.visible and painel.get_global_rect().has_point(get_viewport().get_mouse_position())))

func pedir_saida() -> void:
	if tempo_confirmacao > 0.0:
		terminar()
		return
	tempo_confirmacao = 5.0
	pular.text = "Confirmar saída"
	estado.text = "Você pode rever o guia em Esc > Como jogar."

func terminar() -> void:
	soltar_trancado()
	# O jogador já está jogando: moedas, medo, sanidade e fantasmas que conquistou ficam.
	if do_comeco:
		do_comeco = false
		house.ui.letreiro("VALENDO!", get_viewport().get_visible_rect().size * Vector2(0.5, 0.3))
		GameManager.som.tocar_ui("objetivo")
	apagar_destaques()
	painel.visible = true
	fundo.color.a = 0.0
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atual = passos.size()
	hide()

# segurou um vaso: alguém do cômodo dele (ou o mais perto, que vem correndo) fica preso até subir de nível
func trancar_quem_assusta() -> void:
	if is_instance_valid(npc_trancado):
		if npc_trancado.nivel_medo >= nivel_soltar:
			soltar_trancado()
		return
	# o passo já foi cumprido: ele ainda pode estar segurando o vaso, mas ninguém mais fica preso
	if GameManager.total_sustos > sustos_inicial:
		return
	var vaso = null
	for candidato in get_tree().get_nodes_in_group("levitavel"):
		if candidato.segurando:
			vaso = candidato
	if vaso == null:
		return
	var livres = get_tree().get_nodes_in_group("npc").filter(func(n): return n.pode_ser_atraido())
	var no_comodo = livres.filter(func(n): return vaso.na_area(n.global_position))
	var perto = func(a, b): return a.global_position.distance_to(vaso.global_position) < b.global_position.distance_to(vaso.global_position)
	var lugar = Vector2.INF
	if not no_comodo.is_empty():
		no_comodo.sort_custom(perto)
		npc_trancado = no_comodo[0]
		lugar = npc_trancado.global_position
	elif not livres.is_empty():
		livres.sort_custom(perto)
		npc_trancado = livres[0]
		# um ponto da área do vaso, o melhor entre alguns sorteados: perto dele, mas sem ficar em cima
		var melhor = INF
		for i in 12:
			var ponto = house.ponto_na_casa(vaso.global_position + Vector2.from_angle(randf() * TAU) * 90.0)
			var distancia = absf(ponto.distance_to(vaso.global_position) - 90.0)
			if distancia < melhor and vaso.na_area(ponto):
				melhor = distancia
				lugar = ponto
	if npc_trancado == null or lugar == Vector2.INF:
		npc_trancado = null
		return
	nivel_soltar = npc_trancado.nivel_medo + 1
	# o tempo é só um teto: quem solta é subir de nível, ou o tutorial acabar
	npc_trancado.atrair(lugar, 600.0)

func soltar_trancado() -> void:
	if is_instance_valid(npc_trancado) and npc_trancado.atraido:
		npc_trancado.soltar_atracao()
	npc_trancado = null

func rodando() -> bool:
	return visible and atual >= 0 and atual < passos.size()

# Escolhe um vaso com gente na área. Mantém o alvo estável até ficar indisponível.
func levitavel_com_gente() -> Node:
	var vasos = get_tree().get_nodes_in_group("levitavel")
	if is_instance_valid(vaso_atual) and vaso_atual.is_in_group("levitavel"):
		return vaso_atual
	var melhor = objeto_levitavel if is_instance_valid(objeto_levitavel) and objeto_levitavel.is_in_group("levitavel") else null
	var mais = -1
	for vaso in vasos:
		var quantos = gente_na_area_de(vaso)
		if quantos > mais:
			mais = quantos
			melhor = vaso
	vaso_atual = melhor
	return melhor

func gente_na_area_de(vaso: Node2D) -> int:
	return get_tree().get_nodes_in_group("npc").filter(func(n): return vaso.na_area(n.global_position)).size()

# quem o jogador tem que matar, pra seta mostrar onde clicar: o mais embaixo na tela, longe do painel
func marcado_vivo() -> Node:
	var melhor = null
	for npc in house.marcados:
		if is_instance_valid(npc) and npc.is_in_group("npc") and (melhor == null or npc.global_position.y > melhor.global_position.y):
			melhor = npc
	if melhor == null:
		var presentes = get_tree().get_nodes_in_group("npc")
		melhor = presentes.front() if not presentes.is_empty() else null
	return melhor

# o fantasma invocado mais recente (null enquanto o pentagrama ainda não soltou nenhum)
func ultimo_fantasma() -> Node:
	var fantasmas = get_tree().get_nodes_in_group("fantasma")
	return null if fantasmas.is_empty() else fantasmas.back()

# o brilho de quem pulsa volta ao normal (só a cor: o alfa do fantasma aparecendo é de outro tween)
func tirar_brilho(no: CanvasItem) -> void:
	if is_instance_valid(no):
		no.modulate = Color(1, 1, 1, no.modulate.a)

func apagar_destaques() -> void:
	tirar_brilho(destaque)
	tirar_brilho(alvo)
	destaque = null
	alvo = null
	seta.queue_redraw()

# topo do desenho do alvo na tela (acompanha a câmera e o zoom)
func topo_na_tela(no: CanvasItem) -> Vector2:
	if no is Control:
		return no.get_global_transform_with_canvas() * Vector2(no.size.x / 2.0, 0.0)
	if no is Npc:
		# acima da caveira de marcado
		return no.get_global_transform_with_canvas() * Vector2(0, no.marca.position.y - 16.0) if no.marca else no.get_global_transform_with_canvas() * Vector2(0, no.topo_desenho)
	if no is Fantasma:
		var sprite: AnimatedSprite2D = no.get_node("AnimatedSprite2D")
		return sprite.get_global_transform_with_canvas() * sprite.offset - Vector2(0, no.raio_clique * house.camera.zoom.x)
	var retangulo = no.get_rect()
	return no.get_global_transform_with_canvas() * Vector2(retangulo.get_center().x, retangulo.position.y)

# seta grande quicando, com a ponta em cima do alvo
func desenhar_seta() -> void:
	if not rodando() or not painel.visible or concluido:
		return
	var no = alvo if is_instance_valid(alvo) else destaque
	var ponto = Vector2.INF
	if atual == 3:
		var menu = house.ui.get_node("menu_acoes")
		if is_instance_valid(menu.fantasma):
			var i = indice_habilidade(menu.fantasma)
			if i >= 0:
				ponto = menu.get_global_transform_with_canvas() * (menu.centro_icone(i) - Vector2(0, menu.raio_icone))
			else:
				return
		elif house.mirando:
			return
	if ponto == Vector2.INF:
		if not is_instance_valid(no) or (atual == 2 and get_viewport().gui_is_dragging()):
			return
		ponto = topo_na_tela(no)
	var tela = get_viewport().get_visible_rect().size
	# Para um alvo junto ao topo (saldo, objetivos), a seta aponta de baixo para cima.
	var sentido = 1.0
	if ponto.y < 115.0 and no is Control:
		ponto = no.get_global_transform_with_canvas() * Vector2(no.size.x / 2.0, no.size.y)
		sentido = -1.0
	var ponta = ponto.clamp(Vector2(24, 14), tela - Vector2(24, 14)) - Vector2(0, sentido * (8.0 + absf(sin(tempo * 4.5)) * 18.0))
	# a textura aponta pra cima e tem a ponta no centro do topo.
	var tamanho = TEXTURA_SETA.get_size() * ESCALA_SETA
	seta.draw_set_transform(ponta.round(), 0.0, Vector2(1.0, -sentido))
	seta.draw_texture_rect(TEXTURA_SETA, Rect2(Vector2(-tamanho.x / 2.0, 0.0), tamanho), false)
	seta.draw_set_transform_matrix(Transform2D.IDENTITY)
