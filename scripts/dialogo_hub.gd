extends Control

# a conversa com um fantasma do hub (a câmera é do hub): a carta dele entra voando do lado, no lugar da ficha
# dos NPCs e sem cadeado nas habilidades, e as falas passam letra por letra na caixa de baixo.
# clique, espaço ou enter passam a fala (no meio dela, mostram ela inteira); Esc ou botão direito fecham

# ate_o_fim: leu a última fala (fechar no meio é false)
signal fechou(fantasma: Node2D, ate_o_fim: bool)

# as cartas vêm do baralho das fases, com a arte e os números de lá
const BARALHO = preload("res://scene/ui/baralho.tscn")
const PAPEL = Color(0.86, 0.84, 0.76)
const ARQUIVO_DIALOGOS = "res://assets/dialogos.json"

# letras por segundo
@export var velocidade_texto: float = 40.0
@export var escala_carta: float = 0.9
# onde fica o pé da carta: na metade da tela do lado contrário ao fantasma (fração da largura) e a altura
@export var x_carta: float = 0.73
@export var y_carta: float = 730.0

@onready var lugar_carta: Control = $lugar_carta
@onready var caixa: Control = $caixa
@onready var nome: Label = %nome
@onready var texto: Label = %texto
@onready var seta: Control = %seta

var aberto: bool = false
var fantasma: Node2D
var carta: Control
var dialogos: Dictionary = {}
var falas: PackedStringArray
var fala: int = 0
var letras: float = 0.0
var tempo: float = 0.0
# 1: o fantasma na esquerda da tela e a carta na direita; -1 ao contrário
var lado: float = 1.0
# 0 a 1: a caixa sobe e aparece
var entrada: float = 0.0
var topo_caixa: float
var base_caixa: float
var tween: Tween

func _ready() -> void:
	hide()
	topo_caixa = caixa.offset_top
	base_caixa = caixa.offset_bottom
	seta.draw.connect(desenhar_seta)
	var dados = JSON.parse_string(FileAccess.get_file_as_string(ARQUIVO_DIALOGOS))
	if dados is Dictionary:
		dialogos = dados
	else:
		push_warning("Não foi possível carregar os diálogos de " + ARQUIVO_DIALOGOS)

# o nome do nó identifica o personagem (inclusive os dois cavaleiros).
# cada alternativa do JSON tem uma lista de falas, uma por caixa.
func sortear_falas(personagem: String, do_meio: bool) -> PackedStringArray:
	var dados = dialogos.get(personagem, {})
	if dados is Dictionary:
		var chave = "dialogos_meio" if do_meio else "dialogos"
		if GameManager.campanha_concluida():
			if dados.has("dialogos_preso"):
				chave = "dialogos_preso"
			elif dados.has("dialogos_pos_campanha"):
				chave = "dialogos_pos_campanha"
		var lista = dados.get(chave, [])
		if lista is Array and not lista.is_empty():
			var escolhida = lista.pick_random()
			if escolhida is Array and not escolhida.is_empty() and escolhida.all(func(texto_fala): return texto_fala is String):
				return PackedStringArray(escolhida)
	return PackedStringArray([""])

func abrir(alvo: Node2D, do_meio: bool, lado_fantasma: float) -> void:
	fantasma = alvo
	lado = lado_fantasma
	falas = sortear_falas(String(alvo.name), do_meio)

	if carta:
		carta.queue_free()
	carta = criar_carta(alvo.scene_file_path)
	if carta:
		nome.text = carta.get_node("nome").text.replace("\n", " ")
		nome.add_theme_color_override("font_color", Fantasma.COR_TIPO[carta.tipo].lightened(0.45))
	else:
		nome.text = alvo.name.capitalize()
		nome.add_theme_color_override("font_color", PAPEL)

	aberto = true
	show()
	GameManager.som.tocar_ui("carta_pegar")
	comecar_fala(0)

	# a caixa sobe e a carta vem voando de fora da tela, girando, e pisca na cor do tipo quando chega
	var destino = Vector2(get_viewport_rect().size.x * (x_carta if lado > 0.0 else 1.0 - x_carta), y_carta)
	lugar_carta.position = destino + Vector2(700.0 * lado, 200.0)
	lugar_carta.rotation = 0.5 * lado
	lugar_carta.scale = Vector2.ONE * 0.6
	if tween:
		tween.kill()
	tween = create_tween().set_parallel()
	tween.tween_property(self, "entrada", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(lugar_carta, "position", destino, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(lugar_carta, "rotation", 0.0, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(lugar_carta, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if carta:
		tween.tween_callback(carta.piscar).set_delay(0.35)

# a carta do baralho com a cena desse fantasma, só pra mostrar: parada, sem cadeado nem trava e sem o "restam"
func criar_carta(cena: String) -> Control:
	var baralho = BARALHO.instantiate()
	var achada: Control = null
	for c in baralho.get_node("lista").get_children():
		if c.cena and c.cena.resource_path == cena:
			achada = c
			c.get_parent().remove_child(c)
			break
	baralho.free()
	if achada == null:
		return null
	lugar_carta.add_child(achada)
	achada.set_process(false)
	achada.scale = Vector2.ONE * escala_carta
	achada.focus_mode = Control.FOCUS_NONE
	ignorar_mouse(achada)
	for linha in achada.trancadas.values():
		achada.destrancar(linha)
	achada.get_node("trava").hide()
	achada.get_node("restam").hide()
	return achada

func ignorar_mouse(no: Node) -> void:
	if no is Control:
		no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for filho in no.get_children():
		ignorar_mouse(filho)

func comecar_fala(i: int) -> void:
	fala = i
	letras = 0.0
	texto.text = falas[i] if falas[i] != "" else "..."
	texto.visible_characters = 0
	fantasma.falar()

func _input(event: InputEvent) -> void:
	if not aberto:
		return
	var clique = event is InputEventMouseButton and event.pressed
	if event.is_action_pressed("ui_cancel") or (clique and event.button_index == MOUSE_BUTTON_RIGHT):
		fechar()
	elif event.is_action_pressed("ui_accept") or (clique and event.button_index == MOUSE_BUTTON_LEFT):
		avancar()
	else:
		return
	get_viewport().set_input_as_handled()

# no meio da fala mostra ela inteira; inteira, vai pra próxima; na última, fecha
func avancar() -> void:
	if letras < texto.text.length():
		letras = texto.text.length()
	elif fala + 1 < falas.size():
		GameManager.som.tocar_ui("hover_ui")
		comecar_fala(fala + 1)
	else:
		fechar(true)

func fechar(ate_o_fim: bool = false) -> void:
	if not aberto:
		return
	aberto = false
	# a caixa desce e a carta sai voando pro lado de onde veio
	if tween:
		tween.kill()
	tween = create_tween().set_parallel()
	tween.tween_property(self, "entrada", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(lugar_carta, "position", lugar_carta.position + Vector2(700.0 * lado, 150.0), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(lugar_carta, "rotation", 0.4 * lado, 0.3)
	tween.chain().tween_callback(hide)
	fechou.emit(fantasma, ate_o_fim)

func _process(delta: float) -> void:
	if not visible:
		return
	tempo += delta
	var total = texto.text.length()
	letras = minf(letras + velocidade_texto * delta, total)
	texto.visible_characters = int(letras)
	seta.visible = aberto and letras >= total
	seta.queue_redraw()
	caixa.offset_top = topo_caixa + (1.0 - entrada) * 360.0
	caixa.offset_bottom = base_caixa + (1.0 - entrada) * 360.0
	caixa.modulate.a = clampf(entrada, 0.0, 1.0)
	if carta:
		# a carta boia e inclina pro mouse, a arte anda junto (parece 3D) e o fantasma dela se mexe
		var meio_carta = lugar_carta.global_position - Vector2(0.0, carta.size.y * escala_carta / 2.0)
		var rel = ((get_global_mouse_position() - meio_carta) / (carta.size * escala_carta / 2.0)).clamp(-Vector2.ONE, Vector2.ONE)
		carta.position = -carta.pivot_offset + Vector2(0.0, sin(tempo * 1.6) * 6.0)
		carta.rotation = sin(tempo * 1.1) * 0.02 + rel.x * 0.04
		var arte: TextureRect = carta.get_node("arte")
		arte.position = arte.position.lerp(carta.arte_base + rel * Vector2(12.0, 6.0), minf(delta * 12.0, 1.0))
		arte.texture = carta.quadro(tempo)

# o triângulo de "continua", quicando no canto da caixa
func desenhar_seta() -> void:
	var y = sin(tempo * 6.0) * 4.0
	var t = seta.size
	seta.draw_colored_polygon(PackedVector2Array([Vector2(0.0, y), Vector2(t.x, y), Vector2(t.x / 2.0, t.y + y)]), PAPEL)
