extends CanvasLayer

# no hub ela não tem "Como jogar" nem "Voltar ao hub": tem a seleção de fases (o hub ouve o sinal) e os créditos
signal abrir_fases
@export var no_hub: bool = false

@onready var botoes: VBoxContainer = %botoes
@onready var config: Config = %config

func _ready() -> void:
	hide()
	config.voltar.connect(botoes.show)
	%continuar.pressed.connect(despausar)
	%como_jogar.pressed.connect(_on_como_jogar)
	%configuracoes.pressed.connect(_on_configuracoes)
	%menu.pressed.connect(_on_menu)
	%fases.pressed.connect(_on_fases)
	%creditos.pressed.connect(_on_creditos)
	%sair.pressed.connect(get_tree().quit)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if visible:
			despausar()
		else:
			pausar()
		get_viewport().set_input_as_handled()

func pausar() -> void:
	get_tree().paused = true
	%como_jogar.visible = not no_hub and GameManager.house.tem_tutorial
	%menu.visible = not no_hub
	%fases.visible = no_hub
	%creditos.visible = no_hub
	botoes.show()
	config.hide()
	show()

func despausar() -> void:
	get_tree().paused = false
	hide()

func _on_como_jogar() -> void:
	despausar()
	GameManager.house.tutorial.comecar(GameManager.house)

func _on_configuracoes() -> void:
	botoes.hide()
	config.show()

func _on_menu() -> void:
	despausar()
	# se pausou segurando um fantasma ou uma carta, o jogo ficou em câmera lenta
	GameManager.tempo_normal()
	get_tree().change_scene_to_file("res://scene/hub.tscn")

func _on_fases() -> void:
	despausar()
	abrir_fases.emit()

func _on_creditos() -> void:
	despausar()
	get_tree().change_scene_to_file("res://scene/credito.tscn")
