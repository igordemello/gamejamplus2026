extends CanvasLayer

# ficha do npc clicado (area_jogo): a câmera desliza e dá zoom nele, o mundo fica em câmera lenta e a lista de
# eficácia (fraqueza, eficaz, neutro, não eficaz) revela uma categoria a cada nível de medo (Npc.NIVEL_CATEGORIA),
# de baixo pra cima. fecha com o botão, clique fora, botão direito ou Esc

const PAPEL = Color(0.86, 0.84, 0.76)
const CADEADO = preload("res://assets/UI/cadeado2.png")
const MARGEM_TELA = 40.0

# câmera lenta enquanto aberto (o mesmo valor do menu de ações)
@export var tempo_lento: float = 0.25

@onready var painel: PanelContainer = $painel
@onready var retrato: TextureRect = %retrato
@onready var nome: Label = %nome
@onready var lbl_medo: Label = %lbl_medo
@onready var niveis: Control = %niveis
@onready var barra: Control = %barra
@onready var lbl_barra: Label = %lbl_barra
@onready var sanidade: Control = %sanidade
@onready var lbl_sanidade: Label = %lbl_sanidade
@onready var arvore: VBoxContainer = %arvore
@onready var area_jogo = $"../UI_main/area_jogo"

var npc: Npc
var aberto: bool = false
# o nível de medo que a lista mostra (-1 = ainda não montou)
var nivel_mostrado: int = -1
# o medidor guarda os últimos valores: o painel ainda aparece sumindo depois que o npc sai
var barra_mostrada: float = 0.0
var sanidade_mostrada: float = 1.0
# lado da tela do painel: 1 = direita (o npc fica na esquerda), -1 = esquerda
var lado: float = 1.0
# 0 → 1 quando abre: o painel desliza da borda e aparece
var entrada: float = 0.0
var tween_entrada: Tween
# cada linha da lista: marcador (a linha e a bolinha), caixa, categoria, cadeado, tipo (com o estilo na cor dele),
# texto e o pulso quando acende
var nos: Array[Dictionary] = []
var estilo_liberado: StyleBoxFlat
var estilo_bloqueado: StyleBoxFlat

func _ready() -> void:
	hide()
	%fechar.pressed.connect(fechar)
	niveis.draw.connect(desenhar_niveis)
	barra.draw.connect(func(): desenhar_barra(barra, barra_mostrada, Color.WHITE))
	sanidade.draw.connect(func(): desenhar_barra(sanidade, sanidade_mostrada, PAPEL))
	estilo_liberado = estilo_no(Color(0.17, 0.15, 0.19))
	estilo_bloqueado = estilo_no(Color(0.1, 0.085, 0.12))
	for i in Npc.CATEGORIAS.size():
		criar_no(i)

func estilo_no(cor: Color) -> StyleBoxFlat:
	var estilo = StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.set_content_margin_all(14.0)
	return estilo

# uma linha da lista: marcador na linha vertical e, do lado, a caixa com a categoria e o tipo (ou o cadeado)
func criar_no(i: int) -> void:
	var linha = HBoxContainer.new()
	linha.add_theme_constant_override("separation", 14)
	arvore.add_child(linha)

	var marcador = Control.new()
	marcador.custom_minimum_size.x = 36.0
	marcador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marcador.draw.connect(desenhar_marcador.bind(i))
	linha.add_child(marcador)

	var espaco = MarginContainer.new()
	espaco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	espaco.add_theme_constant_override("margin_top", 7)
	espaco.add_theme_constant_override("margin_bottom", 7)
	linha.add_child(espaco)

	var caixa = PanelContainer.new()
	espaco.add_child(caixa)
	var conteudo = HBoxContainer.new()
	conteudo.add_theme_constant_override("separation", 12)
	caixa.add_child(conteudo)

	var categoria = Label.new()
	categoria.text = Npc.CATEGORIAS[i]
	categoria.custom_minimum_size.x = 150.0
	categoria.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	categoria.add_theme_font_size_override("font_size", 28)
	categoria.add_theme_color_override("font_color", PAPEL)
	conteudo.add_child(categoria)

	var cadeado = TextureRect.new()
	cadeado.texture = CADEADO
	cadeado.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cadeado.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	conteudo.add_child(cadeado)

	# o tipo numa faixa da cor dele, igual à das cartas
	var estilo_tipo = StyleBoxFlat.new()
	estilo_tipo.content_margin_left = 12.0
	estilo_tipo.content_margin_right = 12.0
	estilo_tipo.content_margin_top = 2.0
	estilo_tipo.content_margin_bottom = 2.0
	var tipo = Label.new()
	tipo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tipo.add_theme_font_size_override("font_size", 28)
	tipo.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	tipo.add_theme_stylebox_override("normal", estilo_tipo)
	conteudo.add_child(tipo)

	var texto = Label.new()
	texto.custom_minimum_size.x = 160.0
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.add_theme_font_size_override("font_size", 22)
	conteudo.add_child(texto)
	nos.append({"marcador": marcador, "caixa": caixa, "categoria": categoria, "cadeado": cadeado, "tipo": tipo,
		"estilo_tipo": estilo_tipo, "texto": texto, "pulso": 0.0})

func abrir(alvo: Npc) -> void:
	if aberto and alvo == npc:
		return
	var camera = GameManager.house.camera
	var trocando = aberto
	npc = alvo
	# onde ele cabe na tela (o limite da câmera pode empurrar): o painel vai pro outro lado
	var centro = Vector2(0.0, (alvo.topo_desenho + alvo.altura_sprite) / 2.0)
	var tela = get_viewport().get_visible_rect().size
	var x_tela = tela.x / 2.0 + (alvo.global_position.x + centro.x - camera.posicao_foco(alvo, centro, 1.0).x) * camera.zoom_foco
	lado = 1.0 if x_tela < tela.x * 0.55 else -1.0
	camera.focar(alvo, centro, lado)

	var dados = alvo.dados_lore()
	nome.text = dados.nome
	retrato.texture = alvo.sprite.sprite_frames.get_frame_texture("andar", 0)
	# uns 120 px de altura: em pixel inteiro (dobra) se o desenho é pequeno, encolhido se é grande
	var tamanho = retrato.texture.get_size()
	var fator = 120.0 / tamanho.y
	retrato.custom_minimum_size = tamanho * (roundf(fator) if fator >= 1.0 else fator)
	atualizar(false)

	if not aberto:
		aberto = true
		GameManager.mudar_tempo(tempo_lento, 0.15)
	# trocar de npc dá um empurrãozinho no painel
	if trocando:
		entrada = 0.5
	if tween_entrada:
		tween_entrada.kill()
	tween_entrada = create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween_entrada.tween_property(self, "entrada", 1.0, 0.25)
	show()
	posicionar()

# volta_tempo = false quando quem fechou já cuida do tempo (menu de ações, arraste de carta)
func fechar(volta_tempo: bool = true) -> void:
	if not aberto:
		return
	aberto = false
	npc = null
	var casa = GameManager.house
	if is_instance_valid(casa):
		casa.camera.soltar_foco()
	if volta_tempo:
		GameManager.mudar_tempo(1.0, 0.1)
	if tween_entrada:
		tween_entrada.kill()
	tween_entrada = create_tween().set_ignore_time_scale()
	tween_entrada.tween_property(self, "entrada", 0.0, 0.15)
	tween_entrada.tween_callback(func():
		if not aberto:
			hide())

# saiu da casa (menu principal) com a lore aberta: o tempo volta ao normal
func _exit_tree() -> void:
	if aberto:
		GameManager.tempo_normal()

func _input(event: InputEvent) -> void:
	if not aberto:
		return
	if event.is_action_pressed("ui_cancel"):
		# o Esc é só da lore: a pausa não abre junto
		fechar()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			fechar()
		elif event.button_index == MOUSE_BUTTON_LEFT and not painel.get_global_rect().has_point(event.position):
			# clique fora fecha, menos em outro npc: aí a area_jogo troca o foco (fantasma na frente tem prioridade)
			if area_jogo.fantasma_sob_mouse() or area_jogo.npc_sob_mouse() == null:
				fechar()

func _process(_delta: float) -> void:
	if not visible:
		return
	posicionar()
	if not aberto:
		return
	# saiu da festa, infartou ou foi liberado
	if not is_instance_valid(npc) or not npc.is_in_group("npc") or npc.current_estado == Npc.Estado.Infarta:
		fechar()
	# pegou uma carta da loja: ela cuida do tempo
	elif get_viewport().gui_is_dragging():
		fechar(false)
	elif npc.nivel_medo != nivel_mostrado:
		atualizar(true)
	if is_instance_valid(npc):
		barra_mostrada = npc.barra_mostrada / 100.0
		sanidade_mostrada = npc.sanidade / npc.sanidade_maxima
		lbl_barra.text = "Medo %d/100" % floori(npc.barra_susto)
		lbl_sanidade.text = "Sanidade %d/%d" % [roundi(npc.sanidade), roundi(npc.sanidade_maxima)]
		barra.queue_redraw()
		sanidade.queue_redraw()

func posicionar() -> void:
	var tela = get_viewport().get_visible_rect().size
	painel.modulate.a = entrada
	painel.reset_size()
	var x = tela.x - painel.size.x - MARGEM_TELA if lado > 0.0 else MARGEM_TELA
	painel.position = Vector2(x + (1.0 - entrada) * 80.0 * lado, maxf((tela.y - painel.size.y) / 2.0 - 40.0, 16.0))

# a categoria i já aparece no nível de medo que a lista mostra
func revelada(i: int) -> bool:
	return nivel_mostrado >= Npc.NIVEL_CATEGORIA[i]

# a próxima a aparecer
func proxima(i: int) -> bool:
	return Npc.NIVEL_CATEGORIA[i] == nivel_mostrado + 1

# monta a lista pro nível de medo de agora; acender = a categoria que acabou de aparecer brilha
func atualizar(acender: bool) -> void:
	var antes = nivel_mostrado
	nivel_mostrado = npc.nivel_medo
	var tipos = npc.tipos_por_categoria()
	lbl_medo.text = "Nível de medo %d/5 - %s" % [nivel_mostrado, Npc.NOME_NIVEL[nivel_mostrado]]
	niveis.queue_redraw()
	for i in nos.size():
		var no = nos[i]
		var texto: Label = no.texto
		var vista = revelada(i)
		no.caixa.add_theme_stylebox_override("panel", estilo_liberado if vista else estilo_bloqueado)
		no.cadeado.visible = not vista
		no.tipo.visible = vista
		no.categoria.modulate.a = 1.0 if vista else (0.7 if proxima(i) else 0.4)
		if vista:
			no.tipo.text = Fantasma.NOME_TIPO[tipos[i]]
			no.estilo_tipo.bg_color = Fantasma.COR_TIPO[tipos[i]]
			var vezes: float = Npc.MEDO_CATEGORIA[i]
			texto.text = "Medo x%s" % (str(int(vezes)) if vezes == int(vezes) else str(vezes)) + (" e mata do coração" if i == 0 else "")
			texto.add_theme_color_override("font_color", PAPEL)
		elif proxima(i):
			texto.text = "Revela no nível de medo %d" % Npc.NIVEL_CATEGORIA[i]
			texto.add_theme_color_override("font_color", Color(PAPEL, 0.7))
			no.cadeado.modulate.a = 0.7
		else:
			texto.text = "???"
			texto.add_theme_color_override("font_color", Color(PAPEL, 0.35))
			no.cadeado.modulate.a = 0.35
		no.marcador.queue_redraw()
		if acender and vista and antes < Npc.NIVEL_CATEGORIA[i]:
			acender_no(i)

# a categoria que acabou de aparecer dá um pulinho, brilha e solta um anel na linha
func acender_no(i: int) -> void:
	var no = nos[i]
	var caixa: Control = no.caixa
	caixa.pivot_offset = caixa.size / 2.0
	caixa.scale = Vector2(1.05, 1.05)
	caixa.modulate = Color(2.2, 2.2, 2.2)
	var tween = create_tween().set_parallel().set_ignore_time_scale()
	tween.tween_property(caixa, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(caixa, "modulate", Color.WHITE, 0.6)
	tween.tween_method(pulsar_no.bind(i), 1.0, 0.0, 0.6)

func pulsar_no(valor: float, i: int) -> void:
	nos[i].pulso = valor
	nos[i].marcador.queue_redraw()

# a linha vertical liga uma categoria à de cima e acende de baixo pra cima, como um termômetro de medo
func desenhar_marcador(i: int) -> void:
	var m: Control = nos[i].marcador
	var centro = m.size / 2.0
	var acesa = Color(PAPEL, 0.8)
	var apagada = Color(PAPEL, 0.22)
	if i > 0:
		m.draw_line(Vector2(centro.x, 0.0), centro, acesa if revelada(i - 1) else apagada, 3.0)
	if i < nos.size() - 1:
		m.draw_line(centro, Vector2(centro.x, m.size.y), acesa if revelada(i) else apagada, 3.0)
	if revelada(i):
		m.draw_circle(centro, 10.0, PAPEL)
	else:
		m.draw_circle(centro, 9.0, Color(0.05, 0.04, 0.06))
		m.draw_arc(centro, 8.0, 0.0, TAU, 24, Color(PAPEL, 0.7 if proxima(i) else 0.3), 3.0, true)
	var pulso: float = nos[i].pulso
	if pulso > 0.0:
		m.draw_arc(centro, 10.0 + (1.0 - pulso) * 20.0, 0.0, TAU, 32, Color(PAPEL, pulso), 3.0, true)

# o medidor de cima do npc (Npc._desenhar_medidor) em 3x: os 5 quadradinhos de nível, a barra de medo e a sanidade
const CINZA = Color(0.25, 0.25, 0.25)

func desenhar_niveis() -> void:
	var passo = (niveis.size.x - 6.0 - 27.0) / 4.0
	for i in 5:
		var quadrado = Rect2(3.0 + i * passo, 3.0, 27.0, 21.0)
		niveis.draw_rect(quadrado.grow(3.0), Color.BLACK)
		niveis.draw_rect(quadrado, Color.WHITE if i < nivel_mostrado else CINZA)

func desenhar_barra(no: Control, valor: float, cor: Color) -> void:
	var fundo = Rect2(Vector2(3.0, 3.0), no.size - Vector2(6.0, 6.0))
	no.draw_rect(fundo.grow(3.0), Color.BLACK)
	no.draw_rect(fundo, CINZA)
	no.draw_rect(Rect2(fundo.position, Vector2(fundo.size.x * clampf(valor, 0.0, 1.0), fundo.size.y)), cor)
