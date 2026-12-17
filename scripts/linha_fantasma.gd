extends Control

# uma linha da lista de fantasmas (lista_fantasmas.gd): o desenho e o nome de um fantasma que está na casa.
# mouse em cima acende o contorno dele no mapa, clique leva a câmera até ele. como no morador.gd, o botão anda
# solto dentro do espaço da grade

@onready var botao: Button = $botao
@onready var icone: TextureRect = $botao/icone
@onready var nome: Label = $botao/nome

var fantasma: Node2D
var entrada: float = 0.0
var hover: float = 0.0
var soco: float = 0.0
var em_cima: bool = false

func _ready() -> void:
	botao.pressed.connect(clicar)
	botao.mouse_entered.connect(pular_icone.bind(1.3))

# desenho e nome vêm da carta dele; sem carta (invocado por outro meio), do próprio desenho
func mostrar(alvo: Node2D, cartas: Array, espera: float) -> void:
	fantasma = alvo
	nome.text = String(fantasma.name)
	for carta in cartas:
		if carta.cena and carta.cena.resource_path == fantasma.scene_file_path:
			icone.texture = carta.icone
			nome.text = carta.get_node("nome").text
	if icone.texture == null:
		var sprite: AnimatedSprite2D = fantasma.get_node("AnimatedSprite2D")
		icone.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	# chega deslizando da direita
	entrada = 70.0
	botao.modulate.a = 0.0
	var tween = create_tween().set_ignore_time_scale()
	tween.tween_interval(espera)
	tween.tween_property(self, "entrada", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(botao, "modulate:a", 1.0, 0.2)

func _process(delta: float) -> void:
	# morreu (morcego) ou foi capturado (cientista): sai da lista
	if not is_instance_valid(fantasma) or not fantasma.is_in_group("fantasma"):
		sumir()
		return
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	if botao.is_hovered() != em_cima:
		em_cima = botao.is_hovered()
		fantasma.destacado = em_cima
	hover = lerpf(hover, 1.0 if em_cima else 0.0, minf(15.0 * real, 1.0))
	soco = maxf(soco - 5.0 * real, 0.0)
	botao.position = Vector2(entrada - 8.0 * hover, 0.0)
	botao.scale = Vector2.ONE * (1.0 + 0.04 * hover - 0.08 * soco)

func clicar() -> void:
	soco = 1.0
	pular_icone(1.5)
	GameManager.som.tocar_ui("hover_carta")
	GameManager.house.camera.aproximar_de(fantasma.global_position)

func pular_icone(tamanho: float) -> void:
	icone.scale = Vector2.ONE * tamanho
	var tween = icone.create_tween().set_ignore_time_scale()
	tween.tween_property(icone, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# pisca vermelho, encolhe e some
func sumir() -> void:
	set_process(false)
	if is_instance_valid(fantasma):
		fantasma.destacado = false
	botao.disabled = true
	botao.modulate = Color(2.0, 0.6, 0.55)
	var tween = create_tween().set_ignore_time_scale().set_parallel()
	tween.tween_property(botao, "modulate", Color(1, 1, 1, 0), 0.4)
	tween.tween_property(botao, "scale", Vector2(0.6, 0.6), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)
