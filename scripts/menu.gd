extends Control


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	GameManager.som.tocar_musica("menu")
	# cada fase da lista é um botão com a cena dela na metadata "cena" (fase nova: duplica o botão e troca a cena e a imagem)
	for fase in $fases/lista.get_children():
		if fase.has_meta("cena"):
			fase.pressed.connect(get_tree().change_scene_to_file.bind(fase.get_meta("cena")))


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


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
