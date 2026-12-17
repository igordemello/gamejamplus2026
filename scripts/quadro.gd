extends PanelContainer

# janela do canto direito que abre e fecha pelo botão do cabeçalho, como os objetivos (moradores.gd e
# lista_fantasmas.gd estendem esta), mas não fecha sozinha. a setinha vem do ui_main.
# com a ficha de um npc aberta (pela linha ou pelo mapa) fecha, e volta a abrir no fim se estava aberta antes.
# fica embaixo do painel acima e segue ele por mola

const MOLA = 260.0
const AMORTECIMENTO = 18.0
# não desce até as cartas: comprida demais (endless lotado), encolhe mais
const ESPACO_CARTAS = 130.0

# o painel de cima, que ela segue
@export var acima: Control
@export var margem: float = 12.0
# tamanho da janela (o canto de cima à direita fica no lugar)
@export var escala: float = 0.8

@onready var botao: Button = %botao
@onready var recorte: Control = %recorte
@onready var corpo: Control = %corpo
@onready var ui = get_parent()

# 1 = aberto, 0 = só a barra do título
var aberto: bool = true
var abertura: float = 1.0
var tween_abertura: Tween
var na_lore: bool = false
var aberto_antes_da_lore: bool = false
var vel_y: float = 0.0
var posicionado: bool = false

func _ready() -> void:
	botao.pressed.connect(func(): abrir(not aberto))
	botao.draw.connect(func(): ui.desenhar_seta(botao, abertura))

func _process(delta: float) -> void:
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	var lore = GameManager.house.get_node("lore")
	if lore.aberto != na_lore:
		na_lore = lore.aberto
		if na_lore:
			aberto_antes_da_lore = aberto
			abrir(false)
		elif aberto_antes_da_lore:
			abrir(true)
	mostrar(abertura)
	acompanhar(real)

func abrir(sim: bool = true) -> void:
	if sim == aberto:
		return
	aberto = sim
	if tween_abertura:
		tween_abertura.kill()
	tween_abertura = create_tween().set_ignore_time_scale()
	tween_abertura.tween_method(mostrar, abertura, 1.0 if sim else 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# t de 0 a 1: o corpo encolhe (cortado, subindo e sumindo) até sobrar a barra do título
func mostrar(t: float) -> void:
	abertura = t
	recorte.visible = t > 0.0
	recorte.custom_minimum_size.y = corpo.get_combined_minimum_size().y * t
	# offset, não position: o corpo é ancorado e position fixaria a largura que ele tem na hora
	corpo.offset_top = -(1.0 - t) * 18.0
	corpo.modulate.a = t
	botao.queue_redraw()

# a moradores troca pelo placar no endless
func painel_acima() -> Control:
	return acima

func acompanhar(real: float) -> void:
	var alvo = painel_acima().get_global_rect().end.y + margem
	if not posicionado:
		posicionado = true
		position.y = alvo
	vel_y += (alvo - position.y) * MOLA * real
	vel_y *= exp(-AMORTECIMENTO * real)
	position.y += vel_y * real
	# o painel só cresce sozinho: encolhe de volta quando fecha ou sai alguém
	reset_size()
	pivot_offset = Vector2(size.x, 0.0)
	scale = Vector2.ONE * minf(escala, maxf((get_viewport_rect().size.y - ESPACO_CARTAS - position.y) / size.y, 0.5))
