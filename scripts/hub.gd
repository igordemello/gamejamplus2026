extends Node2D

# o hub: a sala do pentagrama, onde o jogo começa. quando o jogo abre, a câmera fica perto do pentagrama, que
# se desenha com as velas surgindo em volta, e o botão Jogar se forma de faíscas flutuando em cima dele
# (a sombra dele cai no meio do pentagrama); apertou, o pentagrama
# estoura, a câmera se afasta até a vista inteira e os fantasmas vão aparecendo. aí a câmera é a das fases (camera.gd):
# rodinha dá zoom e o botão direito arrasta. clicar num fantasma abre a conversa com ele (a caveira leva pra
# seleção de fases). a pausa (Esc) tem a config e os créditos

# zoom perto do pentagrama, antes do Jogar
@export var zoom_perto: float = 2.6
# na intro a câmera fica um pouco acima do pentagrama, pra ele ficar embaixo do Jogar (em px do mundo)
@export var desvio_intro: Vector2 = Vector2(0, -25)
# a intro: quanto o escuro leva pra clarear e o pentagrama pra se desenhar (o Jogar se forma em
# ui/jogar/invocacao, que tem a duração dele)
@export var duracao_fade: float = 1.2
@export var duracao_desenho: float = 1.6
# quanto a câmera leva pra se afastar
@export var duracao_saida: float = 1.6
# os fantasmas aparecem quando o estouro chega neles: px por segundo (no chão ele é achatado pela metade)
@export var velocidade_estouro: float = 700.0
# na conversa o fantasma sobe esse tanto na tela (px de tela), pra caixa de baixo não cobrir ele
@export var subida_conversa: float = 150.0
# posições dos círculos de prisão nas laterais e abaixo do pentagrama
@export var posicoes_presos: Dictionary[StringName, Vector2] = {
	&"crianca": Vector2(480, 620),
	&"diabrete": Vector2(635, 700),
	&"zumbi": Vector2(500, 835),
	&"geleia": Vector2(820, 885),
	&"morcego": Vector2(1098, 885),
	&"cao": Vector2(1283, 700),
	&"possuida": Vector2(1438, 650),
	&"palhaco": Vector2(1418, 835),
	&"assassinada": Vector2(959, 895),
}

@onready var camera: Camera2D = $camera
@onready var pentagrama: Node2D = $pentagrama
@onready var simbolo: Sprite2D = $pentagrama/simbolo
@onready var brilho_chao: Sprite2D = $pentagrama/brilho
@onready var luz: PointLight2D = $pentagrama/luz
@onready var brasas: CPUParticles2D = $pentagrama/brasas
@onready var sombra: Node2D = $pentagrama/sombra_jogar
@onready var jogar: Button = $ui/jogar
@onready var halo: TextureRect = $ui/jogar/halo
@onready var invocacao: Control = $ui/jogar/invocacao
@onready var fade: ColorRect = $ui/fade
@onready var clarao: ColorRect = $ui/clarao
@onready var logo: TextureRect = $ui/logo
@onready var selecao: Control = $ui/selecao_fases
@onready var dialogo: Control = $ui/dialogo
@onready var pos: ColorRect = $pos/tela

var na_intro: bool = false
var tempo: float = 0.0
# 0 a 1: o mouse em cima do Jogar
var hover: float = 0.0
# o pentagrama acende forte no Jogar e vai voltando pra 1
var forca: float = 1.0
var tremida: float = 0.0
# o pulinho do Jogar quando acaba de se formar
var pulo: float = 0.0
# a câmera na intro e na saída: os tweens mexem nesses dois e o _process aplica, com a respiração e a tremida por cima
var centro: Vector2
var zoom_atual: float
# a luz parada é a que está na cena (o que se vê no editor); o pulso e o hover mexem em cima dela
var cor_simbolo: Color
var alfa_brilho: float
var energia_luz: float
var alfa_halo: float
var alfa_logo: float
var alfa_sombra: float
var escala_sombra: Vector2
var posicao_sombra: Vector2
# onde o Jogar fica parado (ele boia em volta disso)
var topo_jogar: float
var base_jogar: float
# o sorteado do meio do pentagrama (fala o diálogo do meio) e o que está embaixo do mouse
var do_meio: Node2D
var em_cima: Node2D

func _ready() -> void:
	GameManager.house = null
	GameManager.tempo_normal()
	GameManager.som.tocar_musica("menu")
	cor_simbolo = simbolo.modulate
	alfa_brilho = brilho_chao.modulate.a
	energia_luz = luz.energy
	alfa_halo = halo.modulate.a
	alfa_logo = logo.modulate.a
	alfa_sombra = sombra.modulate.a
	escala_sombra = sombra.scale
	posicao_sombra = sombra.position
	topo_jogar = jogar.offset_top
	base_jogar = jogar.offset_bottom
	dialogo.fechou.connect(_on_dialogo_fechou)
	GameManager.slot_alterado.connect(atualizar_fantasmas)
	jogar.pressed.connect(sair_do_pentagrama)
	jogar.mouse_entered.connect(GameManager.som.tocar_ui.bind("hover_ui"))
	invocacao.pronto.connect(jogar_pronto)
	na_intro = GameManager.intro_hub
	atualizar_fantasmas()
	if na_intro:
		# até o fim da saída quem mexe na câmera é o hub
		camera.set_process(false)
		camera.set_process_unhandled_input(false)
		centro = pentagrama.global_position + desvio_intro
		zoom_atual = zoom_perto
		comecar_intro()
	else:
		jogar.hide()
		sombra.hide()
		logo.hide()

func fantasmas() -> Array:
	return $ysort/fantasmas.get_children()

# o hub acompanha o slot ativo, inclusive quando ele é trocado na pausa.
func atualizar_fantasmas() -> void:
	var concluida = GameManager.campanha_concluida()
	do_meio = null
	em_cima = null
	for fantasma in fantasmas():
		fantasma.position = fantasma.posicao_original
		fantasma.destacado = false
		if concluida and posicoes_presos.has(fantasma.name):
			fantasma.prender_no_hub(posicoes_presos[fantasma.name], $prisoes)
		else:
			fantasma.soltar_prisao()
		if na_intro:
			fantasma.esconder()
		else:
			fantasma.escondido = false
			fantasma.show()
	if not concluida:
		sortear_meio()

# o fantasma do meio do pentagrama é sorteado (fora os de pode_ir_pro_meio desligado):
# ele troca de lugar com o que está no meio na cena
func sortear_meio() -> void:
	var meio = pentagrama.global_position
	var estava = fantasmas().reduce(func(a, b): return a if a.meio().distance_to(meio) < b.meio().distance_to(meio) else b)
	do_meio = fantasmas().filter(func(f): return f.pode_ir_pro_meio).pick_random()
	var troca = do_meio.meio() - estava.meio()
	estava.position += troca
	do_meio.position -= troca

func _process(delta: float) -> void:
	tempo += delta
	var batida = batimento(tempo)
	hover = move_toward(hover, 1.0 if na_intro and jogar.is_hovered() else 0.0, delta * 6.0)

	# o pentagrama pulsa de leve no tum-tum e acende um pouco com o mouse no Jogar
	var acesa = forca * (1.0 + 0.2 * batida + 0.3 * hover)
	simbolo.modulate = Color(cor_simbolo.r * acesa, cor_simbolo.g * acesa, cor_simbolo.b * acesa, cor_simbolo.a)
	brilho_chao.modulate.a = alfa_brilho * acesa
	luz.energy = energia_luz * acesa

	if na_intro:
		# o Jogar boia, bate junto com o pentagrama e cresce com o mouse em cima
		var boia = sin(tempo * 1.4) * 8.0 - 10.0 * hover
		jogar.offset_top = topo_jogar + boia
		jogar.offset_bottom = base_jogar + boia
		jogar.pivot_offset = jogar.size / 2.0
		jogar.scale = Vector2.ONE * (1.0 + 0.12 * hover + 0.05 * batida + pulo)
		jogar.rotation = sin(tempo * 1.7) * 0.025 * (1.0 - hover)
		halo.modulate.a = (alfa_halo * (0.7 + 0.3 * batida) + 0.3 * hover) * invocacao.progresso
		mover_sombra(boia)

	# o fantasma embaixo do mouse ganha contorno e a mãozinha (com a câmera já do jogador e nada aberto);
	# conversando, quem fala fica com o contorno
	var achado: Node2D = null
	if camera.is_processing() and not dialogo.aberto and not selecao.visible:
		for fantasma in fantasmas():
			if fantasma.visible and fantasma.mouse_em_cima() and (achado == null or fantasma.global_position.y > achado.global_position.y):
				achado = fantasma
	if achado != em_cima:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if achado else Input.CURSOR_ARROW)
		if achado:
			GameManager.som.tocar_ui("hover_ui")
	em_cima = achado
	for fantasma in fantasmas():
		fantasma.destacado = fantasma == em_cima or (dialogo.aberto and fantasma == dialogo.fantasma)

	# câmera da intro: perto do pentagrama ela respira e chega um pouco mais perto com o mouse no Jogar
	if not camera.is_processing():
		tremida = move_toward(tremida, 0.0, 40.0 * delta)
		var respiro = 1.0 + 0.012 * sin(tempo * 0.9) + 0.035 * hover if na_intro else 1.0
		camera.zoom = Vector2.ONE * zoom_atual * respiro
		camera.position = centro
		camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * tremida / camera.zoom.x

func _unhandled_input(event: InputEvent) -> void:
	if em_cima and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		conversar(em_cima)
		get_viewport().set_input_as_handled()

# a câmera chega no fantasma (como na ficha dos NPCs) e a conversa abre. ele fica no meio da metade da tela
# onde couber, um pouco acima pra caixa de baixo não cobrir, e a carta vai pra outra metade
func conversar(fantasma: Node2D) -> void:
	var centro = fantasma.meio() - fantasma.global_position + Vector2(0.0, subida_conversa / camera.zoom_foco)
	var tela = get_viewport_rect().size
	var x_tela = tela.x / 2.0 + (fantasma.meio().x - camera.posicao_foco(fantasma, centro, 1.0).x) * camera.zoom_foco
	var lado = 1.0 if x_tela < tela.x * 0.55 else -1.0
	camera.focar(fantasma, centro, lado)
	em_cima = null
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	dialogo.abrir(fantasma, fantasma == do_meio, lado)

# a câmera volta pra onde estava; leu a conversa da caveira até o fim, abre a seleção de fases
func _on_dialogo_fechou(fantasma: Node2D, ate_o_fim: bool) -> void:
	camera.soltar_foco()
	if ate_o_fim and fantasma.abre_fases:
		selecao.abrir()

func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

# a sombra do Jogar no chão: segue o tamanho e o giro dele; quanto mais alto ele boia, maior e mais fraca.
# as chamas das velas tremendo fazem ela balançar e piscar
func mover_sombra(boia: float) -> void:
	var chamas = 0.0
	for vela in $ysort/velas.get_children():
		chamas += vela.luz.energy / vela.luz.energia_base - 1.0
	chamas /= maxf($ysort/velas.get_child_count(), 1)
	var altura = -boia / 18.0
	sombra.scale = escala_sombra * jogar.scale * (1.0 + 0.06 * altura)
	sombra.skew = -jogar.rotation * 2.0 + chamas * 0.25
	sombra.position = posicao_sombra + Vector2(chamas * 6.0, 0.0)
	sombra.modulate.a = alfa_sombra * (1.0 - 0.25 * altura) * (1.0 + chamas * 0.4) * invocacao.progresso

# a intro, em ordem: o escuro clareia mostrando só o chão; o pentagrama se desenha e trava no último quadro,
# com as velas surgindo em volta enquanto isso; acende, o Jogar se forma de faíscas e a logo aparece
func comecar_intro() -> void:
	fade.show()
	simbolo.hide()
	brasas.emitting = false
	forca = 0.0
	for vela in $ysort/velas.get_children():
		vela.hide()
	logo.hide()
	jogar.hide()
	# só dá pra apertar depois de formado
	jogar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jogar.focus_mode = Control.FOCUS_NONE
	invocacao.mostrar(0.0)
	var tween = create_tween()
	tween.tween_property(fade, "modulate:a", 0.0, duracao_fade).from(1.0)
	tween.tween_callback(fade.hide)
	tween.tween_interval(0.3)
	tween.tween_callback(desenhar_pentagrama)
	tween.tween_interval(duracao_desenho)
	tween.tween_callback(pentagrama_pronto)
	tween.tween_interval(0.35)
	tween.tween_callback(jogar.show)
	tween.tween_callback(invocacao.invocar)
	tween.tween_callback(GameManager.som.tocar.bind("vush"))

# toca os quadros do pentagrama acendendo aos poucos, e as velas surgem dando a volta, uma atrás da outra
func desenhar_pentagrama() -> void:
	GameManager.som.tocar("ritual")
	simbolo.show()
	var tween = create_tween().set_parallel()
	tween.tween_property(simbolo, "frame", simbolo.hframes - 1, duracao_desenho).from(0)
	tween.tween_property(self, "forca", 1.0, duracao_desenho).from(0.3)
	var velas = velas_em_roda()
	for i in velas.size():
		tween.tween_callback(velas[i].surgir).set_delay(duracao_desenho * (i + 0.5) / velas.size())

# desenhou: acende num tranco e começa a soltar brasas
func pentagrama_pronto() -> void:
	forca = 2.2
	create_tween().tween_property(self, "forca", 1.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pos.chutar(2.0)
	tremida = 5.0
	brasas.emitting = true

# o Jogar se formou: dá um pulinho, fica clicável e a logo do estúdio aparece devagar no canto
func jogar_pronto() -> void:
	GameManager.som.tocar_ui("carta_liberada")
	pulo = 0.25
	create_tween().tween_property(self, "pulo", 0.0, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	jogar.mouse_filter = Control.MOUSE_FILTER_STOP
	jogar.focus_mode = Control.FOCUS_ALL
	jogar.grab_focus()
	logo.show()
	logo.modulate.a = 0.0
	create_tween().tween_property(logo, "modulate:a", alfa_logo, 1.5).set_delay(0.3)

# as velas na ordem de dar a volta no pentagrama
func velas_em_roda() -> Array:
	var velas = $ysort/velas.get_children()
	velas.sort_custom(func(a, b): return (a.global_position - pentagrama.global_position).angle() < (b.global_position - pentagrama.global_position).angle())
	return velas

# tum-tum: duas batidas e um respiro, de 0 a 1
func batimento(t: float) -> float:
	var f = fmod(t, 1.3)
	return exp(-pow(f / 0.07, 2.0)) + 0.6 * exp(-pow((f - 0.25) / 0.07, 2.0))

# o Jogar: o botão estoura, o pentagrama solta um clarão e brasas, as velas labaredam em roda,
# a câmera dá um soquinho pra dentro antes de sair e os fantasmas vão aparecendo, primeiro os mais perto
func sair_do_pentagrama() -> void:
	if not na_intro:
		return
	na_intro = false
	GameManager.intro_hub = false
	jogar.disabled = true
	jogar.release_focus()
	GameManager.som.tocar("vush")
	get_tree().create_timer(0.5).timeout.connect(GameManager.som.tocar.bind("buu_invocacao"))

	var botao = create_tween()
	botao.tween_property(jogar, "scale", Vector2(1.35, 0.7), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	botao.tween_property(jogar, "scale", Vector2(2.8, 2.8), 0.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	botao.parallel().tween_property(jogar, "modulate:a", 0.0, 0.3)
	botao.tween_callback(jogar.hide)
	# a sombra some junto, se espalhando no chão
	var some = create_tween()
	some.tween_property(sombra, "scale", sombra.scale * 2.5, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	some.parallel().tween_property(sombra, "modulate:a", 0.0, 0.25)
	some.tween_callback(sombra.hide)

	clarao.modulate.a = 0.6
	# some embaixo do clarão
	logo.hide()
	create_tween().tween_property(clarao, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pos.chutar(6.0)
	tremida = 16.0
	forca = 3.0
	create_tween().tween_property(self, "forca", 1.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	$pentagrama/explosao.restart()
	for fantasma in fantasmas():
		var distancia = ((fantasma.global_position - pentagrama.global_position) * Vector2(1.0, 2.0)).length()
		get_tree().create_timer(0.15 + distancia / velocidade_estouro).timeout.connect(func():
			if is_instance_valid(fantasma) and fantasmas().has(fantasma):
				fantasma.aparecer())

	# as velas labaredam uma atrás da outra, dando a volta no pentagrama
	var velas = velas_em_roda()
	for i in velas.size():
		get_tree().create_timer(0.05 * i).timeout.connect(velas[i].aticar)

	var cam = create_tween()
	cam.tween_property(self, "zoom_atual", zoom_perto * 1.15, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	cam.tween_property(self, "zoom_atual", camera.zoom_min, duracao_saida).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	cam.parallel().tween_property(self, "centro", camera.limite.get_center(), duracao_saida).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	# chegou: a câmera passa pro jogador (zoom e arrasto)
	cam.tween_callback(camera.set_process.bind(true))
	cam.tween_callback(camera.set_process_unhandled_input.bind(true))
	# e gira de leve, voltando reto quando chega
	var giro = create_tween()
	giro.tween_property(camera, "rotation", 0.06, 0.1)
	giro.tween_property(camera, "rotation", 0.0, duracao_saida).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
