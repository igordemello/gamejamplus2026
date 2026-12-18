extends Control

const INVOCACAO = preload("res://scene/invocacao.tscn")

# a dica escrita ao lado da mira
@export var tamanho_fonte: int = 24

@onready var menu_acoes = $"../menu_acoes"
@onready var lore = $"../../lore"

# ação com mira esperando o clique no mapa
var mira_fantasma: Fantasma
var mira_acao: Acao
var mira_ok: bool = false
# quanto a câmera já tinha sido arrastada quando o botão direito desceu
var arrastado_no_direito: float = 0.0

# o anel no chão aparece no npc que o clique abriria: nenhum com fantasma embaixo, carta sendo arrastada,
# menu de ações aberto ou outro controle (loja, painel de lore) por cima do mouse
func _process(_delta: float) -> void:
	var viewport = get_viewport()
	if mira_fantasma != null:
		processar_mira()
		return
	var poder = GameManager.house.ui.poder
	if poder.ativo():
		poder.processar(self)
		queue_redraw()
		return
	var sobre = viewport.gui_get_hovered_control()
	var alvo: Npc = null
	var objeto = objeto_sob_mouse()
	if not (viewport.gui_is_dragging() or menu_acoes.visible or (sobre != null and sobre != self) or fantasma_sob_mouse() or objeto):
		alvo = npc_sob_mouse()
	# o que já está aberto na lore não precisa
	if alvo == lore.npc:
		alvo = null
	# arrastando a carta da possuída: quem dá pra possuir fica com o anel e esbranquiçado
	var carta = viewport.gui_get_drag_data() if viewport.gui_is_dragging() else null
	for npc in get_tree().get_nodes_in_group("npc"):
		npc.possuivel_agora = possuivel(npc, carta)
		npc.em_destaque = npc == alvo or npc.possuivel_agora
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if alvo or objeto or menu_acoes.acao_no_mouse() else Control.CURSOR_ARROW
	# interruptor pifado: o cursor de proibido (o timer aparece do lado dele)
	if get_tree().get_nodes_in_group("interruptor").any(func(i): return i.pifado() and i.mouse_em_cima()):
		mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN

# clicar num fantasma abre o menu de ações (que fica aberto e cuida dos próprios cliques, menu_acoes.gd);
# clicar num npc (sem fantasma na frente) abre a lore dele
func _gui_input(event: InputEvent) -> void:
	var poder = GameManager.house.ui.poder
	var clique = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if poder.ativo():
		if cancelou_com_direito(event):
			poder.cancelar()
		elif clique:
			poder.clique_no_mapa(self)
			accept_event()
		return
	if mira_fantasma != null:
		if cancelou_com_direito(event):
			terminar_mira()
		elif clique:
			confirmar_mira()
			accept_event()
		return
	if not clique:
		return
	var fantasma = fantasma_sob_mouse()
	if fantasma:
		lore.fechar(false)
		if fantasma.congelado():
			fantasma.avisar_preso()
		else:
			menu_acoes.abrir(fantasma, event.global_position)
		return
	var npc = npc_sob_mouse()
	if npc and not objeto_sob_mouse():
		lore.abrir(npc)

# mirando (ímã ou ação com mira), o botão direito ainda arrasta a câmera: só cancela se for um clique,
# soltando sem ter arrastado. a rodinha também passa direto pra câmera
func cancelou_com_direito(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT):
		return false
	var camera = GameManager.house.camera
	if event.pressed:
		arrastado_no_direito = camera.arrastado
		return false
	return camera.arrastado - arrastado_no_direito < 10.0

# vaso ou interruptor embaixo do mouse: o clique é dele (cada um cuida do próprio clique no _input)
func objeto_sob_mouse() -> bool:
	return (get_tree().get_nodes_in_group("levitavel") + get_tree().get_nodes_in_group("interruptor")).any(func(o): return o.mouse_em_cima())

func fantasma_sob_mouse() -> Fantasma:
	for fantasma in get_tree().get_nodes_in_group("fantasma"):
		if fantasma.mouse_em_cima():
			return fantasma
	return null

# o npc embaixo do mouse; se tem vários, o que tem o meio do desenho mais perto do mouse:
# assim dá pra pegar qualquer um de um grupo mirando nele, não só o que está na frente
func npc_sob_mouse() -> Npc:
	var mouse = GameManager.house.get_global_mouse_position()
	var melhor: Npc = null
	var menor = INF
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc.current_estado == Npc.Estado.Infarta or not npc.mouse_em_cima():
			continue
		var distancia = mouse.distance_to(npc.sprite.global_position + npc.sprite.offset * npc.sprite.global_scale)
		if distancia < menor:
			menor = distancia
			melhor = npc
	return melhor

# ---------- mira
func comecar_mira(fantasma: Fantasma, acao: Acao) -> void:
	mira_fantasma = fantasma
	mira_acao = acao
	GameManager.house.mirando = true
	GameManager.mudar_tempo(menu_acoes.tempo_lento, 0.15)
	for npc in get_tree().get_nodes_in_group("npc"):
		npc.em_destaque = false

func terminar_mira() -> void:
	mira_fantasma = null
	mira_acao = null
	GameManager.house.mirando = false
	GameManager.mudar_tempo(1.0, 0.1)
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	queue_redraw()

func processar_mira() -> void:
	if not is_instance_valid(mira_fantasma) or get_viewport().gui_is_dragging():
		terminar_mira()
		return
	mira_ok = mira_fantasma.mira_valida(mira_acao, GameManager.house.get_global_mouse_position())
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	queue_redraw()

func confirmar_mira() -> void:
	var onde = GameManager.house.get_global_mouse_position()
	if not mira_fantasma.mira_valida(mira_acao, onde):
		mira_fantasma.negar()
		return
	var quem = mira_fantasma
	var acao = mira_acao
	terminar_mira()
	quem.executar_mira(acao, onde)

# Esc cancela a mira sem abrir a pausa
func _input(event: InputEvent) -> void:
	if mira_fantasma != null and event.is_action_pressed("ui_cancel"):
		terminar_mira()
		get_viewport().set_input_as_handled()
	elif GameManager.house.ui.poder.ativo() and event.is_action_pressed("ui_cancel"):
		GameManager.house.ui.poder.cancelar()
		get_viewport().set_input_as_handled()

func _draw() -> void:
	var poder = GameManager.house.ui.poder
	if poder.ativo():
		desenhar_mira(poder.dica(), poder.no_mapa_ok)
		return
	if not is_instance_valid(mira_fantasma):
		return
	if mira_acao.vetor_mira and mira_ok:
		desenhar_vetor_mira()
	desenhar_mira(mira_acao.dica_mira if mira_ok else "Aqui não dá", mira_ok)

# O vetor representa uma direção, então fica visível por cima do cenário e das paredes.
func desenhar_vetor_mira() -> void:
	var centro = get_global_transform_with_canvas().affine_inverse() * mira_fantasma.get_global_transform_with_canvas().origin
	var vetor = get_local_mouse_position() - centro
	if vetor.length() <= 8.0:
		return
	var direcao = vetor.normalized()
	var ponta = centro + vetor.limit_length(240.0)
	var tamanho = minf(18.0, vetor.length() * 0.4)
	var base = ponta - direcao * tamanho
	var lado = direcao.orthogonal() * tamanho * 0.5
	var cor = Color(0.95, 0.95, 0.95, 0.75)
	draw_line(centro, base, cor, 4.0, true)
	draw_colored_polygon(PackedVector2Array([ponta, base + lado, base - lado]), cor)

func desenhar_mira(texto: String, valido: bool) -> void:
	var mouse = get_local_mouse_position()
	var cor = Color(1, 1, 1, 0.9) if valido else Color(1, 0.35, 0.35, 0.8)
	draw_arc(mouse, 26.0, 0.0, TAU, 40, cor, 3.0, true)
	draw_circle(mouse, 4.0, cor)
	draw_string(get_theme_default_font(), mouse + Vector2(36, 8), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_fonte, cor)

func _can_drop_data(_at_position: Vector2, card: Variant) -> bool:
	var pode = pode_soltar(card)
	if is_instance_valid(card.preview):
		card.preview.modulate = Color(1, 1, 1, 0.9) if pode else Color(1, 0.35, 0.35, 0.6)
	return pode

func pode_soltar(card: Variant) -> bool:
	return pode_soltar_em(card, GameManager.house.get_global_mouse_position())

func pode_soltar_em(card: Variant, pos: Vector2) -> bool:
	if card.get("sanidade_possuir"):
		return npc_possuivel_em(card, pos) != null
	if card.pontos_spawn != &"":
		return ponto_livre_perto(card.pontos_spawn, pos) != null
	var house = GameManager.house
	# o corpo inteiro tem que caber, não só o pé (o poder de atrair não tem corpo)
	var meia = card.get("meia_largura")
	if not Fantasma.cabe(pos, meia if meia else 0.0, card.fora_de_casa):
		return false
	if card.fora_de_casa:
		return true
	if house.comodo_proibido(pos, card.comodos_proibidos):
		return false
	# o cômodo vale como prefixo: "quarto" pega quarto, quarto2...
	return card.comodo_spawn == "" or house.comodo_em(pos).begins_with(card.comodo_spawn)

# o fantasma não aparece na hora: sai de um pentagrama que se desenha no chão (invocacao.gd)
func _drop_data(_at_position: Vector2, card: Variant) -> void:
	card.comprou()
	var fantasma: Fantasma = card.cena.instantiate()
	var ponto = ponto_livre_perto(card.pontos_spawn) if card.pontos_spawn != &"" else null
	var invocacao = INVOCACAO.instantiate()
	invocacao.fantasma = fantasma
	var possuido = npc_possuivel_em(card, GameManager.house.get_global_mouse_position()) if card.sanidade_possuir else null
	if ponto:
		# o ponto já fica ocupado durante a invocação
		ponto.ocupante = fantasma
		invocacao.position = ponto.global_position
	elif possuido:
		# ele fica parado em cima do pentagrama até virar o fantasma
		possuido.atordoar(3.0)
		fantasma.possuido = possuido
		invocacao.position = possuido.global_position
	else:
		invocacao.position = GameManager.house.get_global_mouse_position()
	GameManager.house.efeitos_chao.add_child(invocacao)

# a possuída só entra em convidado com a sanidade abaixo do limite dela, fora inimigo e quem está
# preso pelo ímã (marcado pode: possuir conta como morte)
func possuivel(npc: Npc, card: Variant) -> bool:
	var limite = card.get("sanidade_possuir") if card is Object else null
	return limite and npc.sanidade < limite and not npc.atraido and not npc.is_in_group("inimigo") and not is_instance_valid(npc.suspenso_por)

func npc_possuivel_em(card: Variant, pos: Vector2) -> Npc:
	for npc in get_tree().get_nodes_in_group("npc"):
		if possuivel(npc, card) and npc.desenho_contem(pos):
			return npc
	return null

# ponto livre do grupo mais perto do mouse, se tiver algum perto o bastante
func ponto_livre_perto(grupo: StringName, mouse: Vector2 = GameManager.house.get_global_mouse_position()) -> Node2D:
	var mais_perto: Node2D = null
	for ponto in get_tree().get_nodes_in_group(grupo):
		var distancia = ponto.global_position.distance_to(mouse)
		if ponto.livre() and distancia <= ponto.raio and (mais_perto == null or distancia < mais_perto.global_position.distance_to(mouse)):
			mais_perto = ponto
	return mais_perto
