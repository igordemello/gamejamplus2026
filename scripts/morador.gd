extends Control

# uma linha da janela de moradores (moradores.gd): o retrato de um npc e o emoji do nível de medo dele.
# o botão anda solto dentro do espaço da grade, então dá pra balançar sem brigar com o container

const VERMELHO = Color(1, 0.3, 0.28)
const PAPEL = Color(0.86, 0.84, 0.76)
const APAGADO = Color(0.45, 0.45, 0.45, 0.4)
# o recorte do retrato, em pixels do desenho: a cabeça e os ombros
const ROSTO = Vector2(32, 24)
# o emoji fica mais agitado conforme o medo (índice = nível): giro e tremida em pixels
const GIRO = [0.0, 0.0, 0.05, 0.1, 0.16, 0.22]
const TREME = [0.0, 0.0, 0.0, 0.0, 1.0, 2.0]

@onready var botao: Button = $botao
@onready var retrato: TextureRect = $botao/retrato
@onready var emoji: TextureRect = $botao/emoji
@onready var rotulo: Label = $botao/rotulo

var npc: Npc
var emojis: Array[Texture2D] = []
var nivel: int = 0
# "" na festa, "Possuído", "Morreu" ou "Fugiu"
var estado: String = ""
# segundos desde que saiu da festa (o endless tira da lista)
var fora: float = 0.0
# o botão anda pra esquerda no hover, chega deslizando e treme no susto
var entrada: float = 0.0
var hover: float = 0.0
var tremida: float = 0.0
var soco: float = 0.0
var tempo: float = randf() * 10.0
var emoji_pos: Vector2

func _ready() -> void:
	emoji_pos = emoji.position
	botao.pressed.connect(clicar)
	botao.mouse_entered.connect(func():
		if not botao.disabled:
			pular_emoji(1.35))

func mostrar(alvo: Npc, lista: Array[Texture2D], espera: float) -> void:
	npc = alvo
	emojis = lista
	retrato.texture = rosto()
	trocar_nivel(npc.nivel_medo)
	# chega deslizando da direita, um atrás do outro
	entrada = 70.0
	botao.modulate.a = 0.0
	var tween = create_tween().set_ignore_time_scale()
	tween.tween_interval(espera)
	tween.tween_property(self, "entrada", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(botao, "modulate:a", 1.0, 0.2)

func _process(delta: float) -> void:
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	tempo += real
	var agora = estado_agora()
	if agora != estado:
		trocar_estado(agora)
	var batida = 0.0
	if estado == "":
		if npc.nivel_medo != nivel:
			trocar_nivel(npc.nivel_medo)
		# mouse aqui acende o anel dele no mapa (depois da area_jogo, que apaga todo quadro)
		if botao.is_hovered():
			npc.em_destaque = true
		# infartando: a linha treme e o retrato fica vermelho a cada batida do monitor
		if npc.current_estado == Npc.Estado.Infarta:
			batida = npc.pulso
		retrato.modulate = Color.WHITE.lerp(VERMELHO, batida)
	else:
		fora += real
	# aberto na ficha (lore): fica marcado
	var lore = GameManager.house.get_node("lore")
	botao.set_pressed_no_signal(estado == "" and lore.aberto and lore.npc == npc)

	hover = lerpf(hover, 1.0 if botao.is_hovered() and not botao.disabled else 0.0, minf(15.0 * real, 1.0))
	tremida = maxf(tremida - 3.0 * real, 0.0)
	soco = maxf(soco - 5.0 * real, 0.0)
	var chacoalho = roundf(sin(tempo * 70.0) * 5.0 * (tremida + batida))
	botao.position = Vector2(entrada - 8.0 * hover + chacoalho, 0.0)
	botao.scale = Vector2.ONE * (1.0 + 0.04 * hover - 0.08 * soco)
	if estado == "":
		emoji.rotation = sin(tempo * 9.0) * GIRO[nivel]
		emoji.position = emoji_pos + Vector2(roundf(sin(tempo * 37.0) * TREME[nivel]), roundf(cos(tempo * 29.0) * TREME[nivel] * 0.5))

func estado_agora() -> String:
	if estado == "Morreu" or estado == "Fugiu":
		return estado
	if not is_instance_valid(npc):
		return "Morreu"
	if npc.saindo:
		return "Fugiu"
	# só conta a morte quando a linha do monitor fica reta
	if npc.current_estado == Npc.Estado.Infarta:
		return "Morreu" if npc.tempo_infarto >= Npc.INFARTO_PARA else ""
	if npc.is_in_group("npc"):
		return ""
	if npc.is_in_group("possuido"):
		return "Possuído"
	# a possuída nasceu em cima dele
	return "Morreu"

func trocar_nivel(novo: int) -> void:
	var subiu = nivel > 0 and novo > nivel
	nivel = novo
	emoji.texture = emojis[clampi(nivel - 1, 0, emojis.size() - 1)]
	botao.tooltip_text = "%s - %s" % [npc.dados_lore().nome, Npc.NOME_NIVEL[nivel]]
	if subiu:
		pular_emoji(1.9)
		piscar(Color(1.8, 1.8, 1.8))
		tremida = 0.5

# saiu da festa: a linha apaga e o motivo cai por cima como carimbo
func trocar_estado(novo: String) -> void:
	estado = novo
	fora = 0.0
	botao.disabled = novo != ""
	rotulo.visible = novo != ""
	if novo == "":
		retrato.modulate = Color.WHITE
		emoji.modulate = Color.WHITE
		return
	rotulo.text = novo
	rotulo.add_theme_color_override("font_color", VERMELHO if novo == "Morreu" else PAPEL)
	retrato.modulate = APAGADO
	emoji.modulate = APAGADO
	emoji.rotation = 0.0
	emoji.position = emoji_pos
	rotulo.scale = Vector2(2.6, 2.6)
	rotulo.rotation = randf_range(-0.14, 0.14)
	rotulo.modulate.a = 0.0
	var tween = rotulo.create_tween().set_ignore_time_scale()
	tween.tween_property(rotulo, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(rotulo, "modulate:a", 1.0, 0.1)
	tween.tween_callback(func(): tremida = 1.0)
	piscar(Color(2.0, 0.6, 0.55) if novo == "Morreu" else Color(1.6, 1.6, 1.6))

func clicar() -> void:
	soco = 1.0
	pular_emoji(1.5)
	GameManager.som.tocar_ui("hover_carta")
	GameManager.house.get_node("lore").abrir(npc)

func pular_emoji(tamanho: float) -> void:
	emoji.scale = Vector2.ONE * tamanho
	var tween = emoji.create_tween().set_ignore_time_scale()
	tween.tween_property(emoji, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func piscar(cor: Color) -> void:
	botao.modulate = cor
	var tween = botao.create_tween().set_ignore_time_scale()
	tween.tween_property(botao, "modulate", Color.WHITE, 0.4)

# o endless tira quem já saiu
func sumir() -> void:
	set_process(false)
	var tween = create_tween().set_ignore_time_scale()
	tween.tween_property(botao, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)

# a cabeça e os ombros: o topo do que está desenhado no primeiro quadro
func rosto() -> Texture2D:
	var quadro = npc.sprite.sprite_frames.get_frame_texture("andar", 0)
	var imagem = quadro.get_image()
	var topo = imagem.get_used_rect().position.y if imagem and not imagem.is_empty() else 0
	var recorte = AtlasTexture.new()
	recorte.atlas = quadro.atlas if quadro is AtlasTexture else quadro
	var canto = quadro.region.position if quadro is AtlasTexture else Vector2.ZERO
	recorte.region = Rect2(canto + Vector2(0, topo), ROSTO)
	return recorte
