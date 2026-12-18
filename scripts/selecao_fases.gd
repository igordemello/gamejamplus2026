extends Control

# seleção de fase e de modo (Campanha ou Infinitude), aberta pela conversa com o Caveira.
# cada fase da lista é um botão com a cena na metadata "cena" (fase nova: duplica o botão e troca a cena e a imagem)

const CARREGANDO = preload("res://scene/carregando.tscn")

const EXPLICACAO = {
	false: "Esvazie a casa antes de amanhecer e cumpra pelo menos um objetivo.",
	true: "Monte um time de 5 fantasmas e aguente as ondas de convidados. Faça o máximo de pontos!",
}
const DICA_TRAVA = "Conclua a campanha primeiro para liberar a Infinitude."
const CORES_RANK = {"S": Color(1, 0.25, 0.25), "A": Color.WHITE, "B": Color(0.86, 0.84, 0.76), "C": Color(0.86, 0.84, 0.76)}
var carregando: bool = false
@onready var estilo_recorde: StyleBoxFlat = $lista/fase_festa/progresso.get_theme_stylebox("panel")
var estilo_concluido: StyleBoxFlat

func _ready() -> void:
	estilo_concluido = estilo_recorde.duplicate()
	estilo_concluido.set_border_width_all(0)
	for fase in $lista.get_children():
		if fase.has_meta("cena"):
			fase.pressed.connect(jogar.bind(fase.get_meta("cena")))
	$modos/endless.toggled.connect(func(_ligado): atualizar_travas())
	$voltar.pressed.connect(fechar)
	modo_padrao()

func modo_padrao() -> void:
	if GameManager.campanha_concluida():
		$modos/endless.button_pressed = true
	else:
		$modos/campanha.button_pressed = true
	atualizar_travas()

func abrir() -> void:
	modo_padrao()
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)

func fechar() -> void:
	hide()

# o Esc fecha a seleção antes de chegar na pausa
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		fechar()
		get_viewport().set_input_as_handled()

func explicar() -> void:
	$explicacao.text = EXPLICACAO[$modos/endless.button_pressed]

func jogar(cena: String) -> void:
	if carregando:
		return
	atualizar_travas()
	for fase in $lista.get_children():
		if fase.get_meta("cena", "") == cena and fase.disabled:
			return
	carregando = true
	GameManager.endless = $modos/endless.button_pressed
	# a fase demora pra carregar: a tela de carregamento cobre e carrega numa thread
	var tela = CARREGANDO.instantiate()
	get_tree().root.add_child(tela)
	tela.carregar(cena)

# todo quadro: assim o GameManager.liberar_fases mudado pelo Remote aparece na hora
func _process(_delta: float) -> void:
	if visible:
		atualizar_travas()

# cada fase fica trancada até vencer a anterior da lista (o nó "trava" dela é o cadeado por cima da imagem)
func atualizar_travas() -> void:
	var liberado = GameManager.campanha_concluida()
	var botao_endless: Button = $modos/endless
	if not liberado and botao_endless.button_pressed:
		$modos/campanha.button_pressed = true
	botao_endless.disabled = not liberado
	botao_endless.tooltip_text = "" if liberado else DICA_TRAVA
	$modos/endless/cadeado.visible = not liberado
	var infinitude = botao_endless.button_pressed
	explicar()
	var anterior = ""
	for fase in $lista.get_children():
		if not fase.has_meta("cena"):
			continue
		var cena: String = fase.get_meta("cena")
		var vencida = GameManager.fases_vencidas.has(cena)
		var trancada = anterior != "" and not GameManager.fases_vencidas.has(anterior) and not vencida and not GameManager.liberar_fases
		fase.disabled = trancada
		if fase.has_node("trava"):
			fase.get_node("trava").visible = trancada
		var progresso = fase.get_node("progresso")
		progresso.visible = not trancada and (infinitude or vencida)
		if progresso.visible:
			var ancora = 1.0 if infinitude else 0.5
			if progresso.anchor_left != ancora:
				posicionar_progresso(progresso, infinitude)
			var titulo: Label = progresso.get_node("linhas/titulo")
			var valor: Label = progresso.get_node("linhas/valor")
			if infinitude:
				titulo.text = "Recorde"
				valor.text = GameManager.numero(GameManager.recorde_da_fase(cena))
				valor.modulate = Color.WHITE
			else:
				var rank = GameManager.ranks_campanha.get(cena, "")
				titulo.text = "✓ Concluído"
				valor.text = "Rank " + rank if not rank.is_empty() else "Rank —"
				valor.modulate = CORES_RANK.get(rank, Color.WHITE)
		anterior = cena

# o recorde fica no canto da miniatura; o selo da campanha fica no centro do botão
func posicionar_progresso(progresso: PanelContainer, infinitude: bool) -> void:
	if infinitude:
		progresso.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		progresso.offset_left = -266.0
		progresso.offset_top = 22.0
		progresso.offset_right = -36.0
		progresso.offset_bottom = 134.0
		progresso.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		progresso.grow_vertical = Control.GROW_DIRECTION_END
		progresso.add_theme_stylebox_override("panel", estilo_recorde)
	else:
		progresso.set_anchors_preset(Control.PRESET_CENTER)
		progresso.offset_left = -115.0
		progresso.offset_top = -56.0
		progresso.offset_right = 115.0
		progresso.offset_bottom = 56.0
		progresso.grow_horizontal = Control.GROW_DIRECTION_BOTH
		progresso.grow_vertical = Control.GROW_DIRECTION_BOTH
		progresso.add_theme_stylebox_override("panel", estilo_concluido)
