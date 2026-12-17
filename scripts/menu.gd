extends Control

const CARREGANDO = preload("res://scene/carregando.tscn")

const EXPLICACAO = {
	false: "Esvazie a casa antes de amanhecer e cumpra pelo menos um objetivo.",
	true: "Monte um time de 5 fantasmas e aguente as ondas de convidados. Faça o máximo de pontos!",
}


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	GameManager.som.tocar_musica("menu")
	# cada fase da lista é um botão com a cena dela na metadata "cena" (fase nova: duplica o botão e troca a cena e a imagem)
	for fase in $fases/lista.get_children():
		if fase.has_meta("cena"):
			fase.pressed.connect(jogar.bind(fase.get_meta("cena")))
	# volta com o último modo escolhido
	$fases/modos/endless.button_pressed = GameManager.endless
	$fases/modos/campanha.button_pressed = not GameManager.endless
	$fases/modos/endless.toggled.connect(func(_ligado): explicar())
	explicar()
	# voltando da tela de vitória: já abre na seleção de fases
	if GameManager.abrir_selecao_fases:
		GameManager.abrir_selecao_fases = false
		_on_btn_play_button_down()


func explicar() -> void:
	$fases/explicacao.text = EXPLICACAO[$fases/modos/endless.button_pressed]


func jogar(cena: String) -> void:
	GameManager.endless = $fases/modos/endless.button_pressed
	# a casa demora pra carregar: a tela de carregamento cobre e carrega numa thread
	var tela = CARREGANDO.instantiate()
	get_tree().root.add_child(tela)
	tela.carregar(cena)


# todo quadro: assim o GameManager.liberar_fases mudado pelo Remote aparece na hora
func _process(_delta: float) -> void:
	atualizar_travas()


# cada fase fica trancada até vencer a anterior da lista (o nó "trava" dela é o cadeado por cima da imagem)
func atualizar_travas() -> void:
	var anterior = ""
	for fase in $fases/lista.get_children():
		if not fase.has_meta("cena"):
			continue
		var trancada = anterior != "" and not GameManager.fases_vencidas.has(anterior) and not GameManager.liberar_fases
		fase.disabled = trancada
		if fase.has_node("trava"):
			fase.get_node("trava").visible = trancada
		anterior = fase.get_meta("cena")


func _on_btn_play_button_down() -> void:
	$Label.hide()
	$VBoxContainer.hide()
	$fases.show()
	$fases.modulate.a = 0.0
	create_tween().tween_property($fases, "modulate:a", 1.0, 0.2)


func voltar() -> void:
	$fases.hide()
	$Label.show()
	$VBoxContainer.show()


func _unhandled_input(event: InputEvent) -> void:
	if $fases.visible and event.is_action_pressed("ui_cancel"):
		voltar()


func _on_btn_config_button_down() -> void:
	$config.show()


func _on_btn_sair_button_down() -> void:
	get_tree().quit()


func _on_btn_credits_button_down() -> void:
	get_tree().change_scene_to_file("res://scene/credito.tscn")
