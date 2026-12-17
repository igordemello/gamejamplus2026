extends Control

# seleção de fase e de modo (campanha ou endless). hoje abre pela pausa do hub; depois vai abrir conversando com os fantasmas.
# cada fase da lista é um botão com a cena na metadata "cena" (fase nova: duplica o botão e troca a cena e a imagem)

const CARREGANDO = preload("res://scene/carregando.tscn")

const EXPLICACAO = {
	false: "Esvazie a casa antes de amanhecer e cumpra pelo menos um objetivo.",
	true: "Monte um time de 5 fantasmas e aguente as ondas de convidados. Faça o máximo de pontos!",
}

func _ready() -> void:
	for fase in $lista.get_children():
		if fase.has_meta("cena"):
			fase.pressed.connect(jogar.bind(fase.get_meta("cena")))
	# volta com o último modo escolhido
	$modos/endless.button_pressed = GameManager.endless
	$modos/campanha.button_pressed = not GameManager.endless
	$modos/endless.toggled.connect(func(_ligado): explicar())
	$voltar.pressed.connect(fechar)
	explicar()

func abrir() -> void:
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
	var anterior = ""
	for fase in $lista.get_children():
		if not fase.has_meta("cena"):
			continue
		var trancada = anterior != "" and not GameManager.fases_vencidas.has(anterior) and not GameManager.liberar_fases
		fase.disabled = trancada
		if fase.has_node("trava"):
			fase.get_node("trava").visible = trancada
		anterior = fase.get_meta("cena")
