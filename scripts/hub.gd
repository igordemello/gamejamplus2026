extends Node2D

# o hub: a sala do pentagrama, onde o jogo começa. quando o jogo abre, a câmera fica perto do pentagrama
# com o botão Jogar flutuando em cima dele (a sombra dele cai no meio do pentagrama); apertou, o pentagrama
# estoura, a câmera se afasta até a vista inteira e os fantasmas vão aparecendo. aí a câmera é a das fases (camera.gd):
# rodinha dá zoom e o botão direito arrasta. a pausa (Esc) tem a seleção de fases e a config

# zoom perto do pentagrama, antes do Jogar
@export var zoom_perto: float = 2.6
# na intro a câmera fica um pouco acima do pentagrama, pra ele ficar embaixo do Jogar (em px do mundo)
@export var desvio_intro: Vector2 = Vector2(0, -25)
# quanto a câmera leva pra se afastar
@export var duracao_saida: float = 1.6
# os fantasmas aparecem quando o estouro chega neles: px por segundo (no chão ele é achatado pela metade)
@export var velocidade_estouro: float = 700.0

@onready var camera: Camera2D = $camera
@onready var pentagrama: Node2D = $pentagrama
@onready var simbolo: Sprite2D = $pentagrama/simbolo
@onready var brilho_chao: Sprite2D = $pentagrama/brilho
@onready var luz: PointLight2D = $pentagrama/luz
@onready var sombra: Node2D = $pentagrama/sombra_jogar
@onready var jogar: Button = $ui/jogar
@onready var halo: TextureRect = $ui/jogar/halo
@onready var clarao: ColorRect = $ui/clarao
@onready var logo: TextureRect = $ui/logo
@onready var selecao: Control = $ui/selecao_fases
@onready var pos: ColorRect = $pos/tela

var na_intro: bool = false
var tempo: float = 0.0
# 0 a 1: o mouse em cima do Jogar
var hover: float = 0.0
# o pentagrama acende forte no Jogar e vai voltando pra 1
var forca: float = 1.0
var tremida: float = 0.0
# a câmera na intro e na saída: os tweens mexem nesses dois e o _process aplica, com a respiração e a tremida por cima
var centro: Vector2
var zoom_atual: float
# a luz parada é a que está na cena (o que se vê no editor); o pulso e o hover mexem em cima dela
var cor_simbolo: Color
var alfa_brilho: float
var energia_luz: float
var alfa_halo: float
var alfa_sombra: float
var escala_sombra: Vector2
var posicao_sombra: Vector2
# onde o Jogar fica parado (ele boia em volta disso)
var topo_jogar: float
var base_jogar: float

func _ready() -> void:
	GameManager.house = null
	GameManager.tempo_normal()
	GameManager.som.tocar_musica("menu")
	cor_simbolo = simbolo.modulate
	alfa_brilho = brilho_chao.modulate.a
	energia_luz = luz.energy
	alfa_halo = halo.modulate.a
	alfa_sombra = sombra.modulate.a
	escala_sombra = sombra.scale
	posicao_sombra = sombra.position
	topo_jogar = jogar.offset_top
	base_jogar = jogar.offset_bottom
	$pausa.abrir_fases.connect(selecao.abrir)
	jogar.pressed.connect(sair_do_pentagrama)
	jogar.mouse_entered.connect(GameManager.som.tocar_ui.bind("hover_ui"))
	sortear_meio()
	na_intro = GameManager.intro_hub
	if na_intro:
		# até o fim da saída quem mexe na câmera é o hub
		camera.set_process(false)
		camera.set_process_unhandled_input(false)
		centro = pentagrama.global_position + desvio_intro
		zoom_atual = zoom_perto
		for fantasma in fantasmas():
			fantasma.esconder()
		jogar.grab_focus()
		# a logo do estúdio aparece devagar no canto
		var alfa_logo = logo.modulate.a
		logo.modulate.a = 0.0
		create_tween().tween_property(logo, "modulate:a", alfa_logo, 1.5).set_delay(0.6)
	else:
		jogar.hide()
		sombra.hide()
		logo.hide()
	if GameManager.abrir_selecao_fases:
		GameManager.abrir_selecao_fases = false
		selecao.abrir()

func fantasmas() -> Array:
	return $ysort/fantasmas.get_children()

# o fantasma do meio do pentagrama é sorteado (fora os de pode_ir_pro_meio desligado):
# ele troca de lugar com o que está no meio na cena
func sortear_meio() -> void:
	var meio = pentagrama.global_position
	var do_meio = fantasmas().reduce(func(a, b): return a if a.meio().distance_to(meio) < b.meio().distance_to(meio) else b)
	var sorteado = fantasmas().filter(func(f): return f.pode_ir_pro_meio).pick_random()
	var troca = sorteado.meio() - do_meio.meio()
	do_meio.position += troca
	sorteado.position -= troca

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
		jogar.scale = Vector2.ONE * (1.0 + 0.12 * hover + 0.05 * batida)
		jogar.rotation = sin(tempo * 1.7) * 0.025 * (1.0 - hover)
		halo.modulate.a = alfa_halo * (0.7 + 0.3 * batida) + 0.3 * hover
		mover_sombra(boia)

	# câmera da intro: perto do pentagrama ela respira e chega um pouco mais perto com o mouse no Jogar
	if not camera.is_processing():
		tremida = move_toward(tremida, 0.0, 40.0 * delta)
		var respiro = 1.0 + 0.012 * sin(tempo * 0.9) + 0.035 * hover if na_intro else 1.0
		camera.zoom = Vector2.ONE * zoom_atual * respiro
		camera.position = centro
		camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * tremida / camera.zoom.x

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
	sombra.modulate.a = alfa_sombra * (1.0 - 0.25 * altura) * (1.0 + chamas * 0.4)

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
		get_tree().create_timer(0.15 + distancia / velocidade_estouro).timeout.connect(fantasma.aparecer)

	# as velas labaredam uma atrás da outra, dando a volta no pentagrama
	var velas = $ysort/velas.get_children()
	velas.sort_custom(func(a, b): return (a.global_position - pentagrama.global_position).angle() < (b.global_position - pentagrama.global_position).angle())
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
