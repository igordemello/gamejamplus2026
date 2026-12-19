extends CanvasLayer

# no hub ela não tem "Como jogar" nem "Voltar ao hub": tem saves e créditos
@export var no_hub: bool = false

@onready var botoes: VBoxContainer = %botoes
@onready var config: Config = %config
@onready var gerenciar_saves = %gerenciar_saves

func _ready() -> void:
	hide()
	config.voltar.connect(botoes.show)
	gerenciar_saves.voltar.connect(botoes.show)
	%continuar.pressed.connect(despausar)
	%como_jogar.pressed.connect(_on_como_jogar)
	%configuracoes.pressed.connect(_on_configuracoes)
	%saves.pressed.connect(_on_saves)
	%menu.pressed.connect(_on_menu)
	%creditos.pressed.connect(_on_creditos)
	%sair.pressed.connect(_on_sair)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if visible:
			despausar()
		else:
			pausar()
		get_viewport().set_input_as_handled()

func pausar() -> void:
	get_tree().paused = true
	# na campanha só a fase com tutorial; no endless o "Como jogar" é o guia da Infinitude
	%como_jogar.visible = not no_hub and (GameManager.house.tem_tutorial or GameManager.house.endless != null)
	var na_infinitude = not no_hub and GameManager.house.endless != null
	%menu.visible = not no_hub and (na_infinitude or GameManager.primeira_fase_concluida())
	var dica = "O recorde deste mapa será atualizado se você superar sua melhor pontuação." if na_infinitude else ""
	%menu.text = "Voltar ao hub (salvar recorde)" if na_infinitude else "Voltar ao hub"
	%sair.text = "Sair do jogo (salvar recorde)" if na_infinitude else "Sair do jogo"
	%menu.tooltip_text = dica
	%sair.tooltip_text = dica
	%creditos.visible = no_hub
	%saves.visible = no_hub
	botoes.show()
	config.hide()
	gerenciar_saves.hide()
	show()

func despausar() -> void:
	get_tree().paused = false
	gerenciar_saves.hide()
	hide()

func _on_como_jogar() -> void:
	despausar()
	if GameManager.house.endless:
		GameManager.house.endless.abrir_guia()
	else:
		GameManager.house.tutorial.comecar(GameManager.house)

func _on_configuracoes() -> void:
	botoes.hide()
	config.show()

func _on_saves() -> void:
	if no_hub:
		botoes.hide()
		gerenciar_saves.abrir()

func _on_menu() -> void:
	if no_hub or (GameManager.house.endless == null and not GameManager.primeira_fase_concluida()):
		return
	salvar_recorde_endless()
	despausar()
	# se pausou segurando um fantasma ou uma carta, o jogo ficou em câmera lenta
	GameManager.tempo_normal()
	GameManager.intro_hub = false
	get_tree().change_scene_to_file("res://scene/hub.tscn")

func salvar_recorde_endless() -> void:
	if no_hub:
		return
	var endless = GameManager.house.endless
	if endless != null and endless.rodando:
		endless.salvar_recorde()

func _on_sair() -> void:
	salvar_recorde_endless()
	get_tree().quit()

func _on_creditos() -> void:
	despausar()
	get_tree().change_scene_to_file("res://scene/credito.tscn")
