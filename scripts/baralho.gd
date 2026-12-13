extends Control

# as cartas da loja em leque embaixo da tela: em repouso só o topo aparece (a que dá pra comprar, um pouco mais),
# e a que está embaixo do mouse sobe inteira por cima das outras, inclinando pro mouse, com as vizinhas abrindo espaço.
# posição, giro e escala de cada carta seguem o alvo por mola (com quique), em tempo real: na câmera lenta não arrasta

const MOLA = 260.0
const AMORTECIMENTO = 18.0

@export var escala_repouso: float = 0.5
@export var escala_hover: float = 0.9
@export var passo: float = 150.0
@export var graus_por_carta: float = 2.5
# quanto do topo da carta aparece em repouso, e quanto as pontas descem
@export var altura_visivel: float = 110.0
@export var queda_pontas: float = 1.5
# distância da carta levantada até a borda de baixo
@export var folga_baixo: float = 10.0
# a carta que dá pra comprar fica esse tanto mais alta no leque
@export var subida_compravel: float = 16.0
# quanto as vizinhas da levantada abrem pro lado (a do lado; as outras, menos)
@export var afastar: float = 45.0
# câmera lenta enquanto uma carta é arrastada (o mesmo valor do menu de ações)
@export var tempo_lento: float = 0.25

var hover: Control
# carta -> [pé (base-centro), giro e posição dela no leque]
var repouso: Dictionary = {}
var lento: bool = false
var tempo: float = 0.0
var montou: bool = false

func _ready() -> void:
	resized.connect(organizar)
	organizar()

func organizar() -> void:
	var cartas = get_children()
	var n = cartas.size()
	repouso.clear()
	for i in n:
		var carta: Control = cartas[i]
		var d = i - (n - 1) / 2.0
		# com muitas cartas o passo encolhe pra caberem na tela
		var passo_real = passo if n < 2 else minf(passo, (size.x - carta.size.x * escala_repouso - 40.0) / (n - 1))
		var pe = Vector2(size.x / 2.0 + d * passo_real, size.y + carta.size.y * escala_repouso - altura_visivel + queda_pontas * d * d)
		repouso[carta] = [pe, deg_to_rad(graus_por_carta * d), i]
		# na primeira vez elas vêm voando de baixo, uma atrás da outra
		if not montou:
			carta.position = pe - carta.pivot_offset + Vector2(0.0, 400.0)
			carta.scale = Vector2.ONE * escala_repouso
			carta.espera = 0.3 + i * 0.06
	montou = true

# onde a carta quer estar agora: [posição, giro, escala]
func alvo(carta: Control) -> Array:
	var pe: Vector2 = repouso[carta][0]
	if carta == hover:
		var meia = carta.size.x * escala_hover / 2.0
		pe = Vector2(clampf(pe.x, meia, size.x - meia), size.y - folga_baixo)
		var mouse_x = clampf(carta.get_local_mouse_position().x / carta.size.x * 2.0 - 1.0, -1.0, 1.0)
		return [pe - carta.pivot_offset, mouse_x * 0.05, escala_hover]
	# respira no leque, e a que dá pra comprar fica mais à mostra
	pe.y += sin(tempo * 1.6 + carta.fase) * 3.0
	if not carta.disabled:
		pe.y -= subida_compravel
	if hover:
		var distancia = repouso[carta][2] - repouso[hover][2]
		pe.x += signf(distancia) * afastar / absf(distancia)
	# a que está sendo arrastada afunda na mão
	if is_same(get_viewport().gui_get_drag_data(), carta):
		pe.y += 80.0
	return [pe - carta.pivot_offset, repouso[carta][1], escala_repouso]

func escolher(nova: Control) -> void:
	if nova == hover:
		return
	hover = nova
	# o clique só acha a levantada: o Godot ordena o mouse pela árvore e ignora o z_index
	for carta in get_children():
		carta.mouse_filter = Control.MOUSE_FILTER_IGNORE if nova and carta != nova else Control.MOUSE_FILTER_STOP
	if nova:
		GameManager.som.tocar_ui("hover_carta")
		# o fantasma da arte dá um pulinho elástico
		var arte: Control = nova.get_node("arte")
		arte.pivot_offset = arte.size / 2.0
		arte.scale = Vector2(1.25, 0.8)
		create_tween().set_ignore_time_scale().tween_property(arte, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		# e o ícone do custo pula junto
		nova.pulo_icone = 1.0

func sob_mouse(carta: Control, pos: Vector2) -> bool:
	var local = carta.get_global_transform().affine_inverse() * pos
	# a levantada vale até o fim da tela, senão a faixa embaixo dela fica piscando
	var extra = 60.0 if carta == hover else 0.0
	return Rect2(Vector2.ZERO, carta.size + Vector2(0, extra)).has_point(local)

func carta_em(pos: Vector2) -> Control:
	if hover and sob_mouse(hover, pos):
		return hover
	var cartas = get_children()
	cartas.reverse()
	for carta in cartas:
		if sob_mouse(carta, pos):
			return carta
	return null

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not get_viewport().gui_is_dragging():
		escolher(carta_em(event.position))

func _process(delta: float) -> void:
	# arrastando, todas voltam pra repouso
	if hover and get_viewport().gui_is_dragging():
		escolher(null)
	atualizar_tempo()
	var dt = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	tempo += dt
	for carta in get_children():
		if carta.espera > 0.0:
			carta.espera -= dt
			continue
		var a = alvo(carta)
		carta.vel += (a[0] - carta.position) * MOLA * dt
		carta.vel *= exp(-AMORTECIMENTO * dt)
		carta.position += carta.vel * dt
		# o "não" (arrastar sem poder comprar) chacoalha o giro
		carta.tremida = move_toward(carta.tremida, 0.0, dt * 2.5)
		var giro = a[1] + sin(tempo * 45.0) * carta.tremida * 0.15
		carta.vel_giro += (giro - carta.rotation) * MOLA * dt
		carta.vel_giro *= exp(-AMORTECIMENTO * dt)
		carta.rotation += carta.vel_giro * dt
		carta.vel_escala += (a[2] - carta.scale.x) * MOLA * dt
		carta.vel_escala *= exp(-AMORTECIMENTO * dt)
		carta.scale = Vector2.ONE * (carta.scale.x + carta.vel_escala * dt)
		# a levantada fica por cima; a que desce só volta pra trás das outras quando já está pequena
		carta.z_index = 5 if carta == hover else (3 if carta.scale.x > escala_repouso + 0.05 else 0)
		# a arte anda pro lado do mouse (parece 3D)
		var mouse = Vector2.ZERO
		if carta == hover:
			mouse = (carta.get_local_mouse_position() / carta.size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
		var arte: TextureRect = carta.get_node("arte")
		arte.position = arte.position.lerp(carta.arte_base + mouse * Vector2(12.0, 6.0), minf(dt * 12.0, 1.0))
		# com o mouse em cima o fantasma da arte se mexe; saiu, volta pro ícone
		if carta == hover:
			arte.texture = carta.quadro(carta.tempo_animacao)
			carta.tempo_animacao += dt
		elif carta.tempo_animacao > 0.0:
			carta.tempo_animacao = 0.0
			arte.texture = carta.icone
		carta.animar_icone(dt, carta == hover)

# o tempo desliza pra lento enquanto uma carta daqui está sendo arrastada, e volta ao soltar ou cancelar
func atualizar_tempo() -> void:
	var viewport = get_viewport()
	var carta = viewport.gui_get_drag_data()
	var arrastando = viewport.gui_is_dragging() and is_instance_valid(carta) and carta.get_parent() == self
	if arrastando == lento:
		return
	lento = arrastando
	GameManager.mudar_tempo(tempo_lento if arrastando else 1.0, 0.15 if arrastando else 0.1)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		escolher(null)
	# soltar ou cancelar (Esc, botão direito) volta o tempo na hora, mesmo se o jogo estiver pausado
	elif what == NOTIFICATION_DRAG_END:
		atualizar_tempo()

# saiu da casa com uma carta na mão: o tempo volta ao normal
func _exit_tree() -> void:
	if lento:
		GameManager.tempo_normal()
