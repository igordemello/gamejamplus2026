extends SceneTree

# o hub: intro perto do pentagrama com o Jogar e a sombra dele, a saída (câmera afasta, fantasmas aparecem),
# os fantasmas parados no lugar da cena, a pausa com a seleção de fases, e a volta de uma fase sem intro

var falhas: Array = []

func checar(ok: bool, texto: String) -> void:
	print(("OK    " if ok else "FALHA ") + texto)
	if not ok:
		falhas.append(texto)

func esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame

func _initialize() -> void:
	await process_frame
	var gm = root.get_node("GameManager")
	gm.intro_hub = true

	var hub = load("res://scene/hub.tscn").instantiate()
	root.add_child(hub)
	current_scene = hub
	await esperar(3)
	var camera: Camera2D = hub.get_node("camera")
	var jogar: Button = hub.get_node("ui/jogar")
	var fantasmas = hub.fantasmas()
	checar(fantasmas.size() >= 10 and fantasmas.all(func(f): return f.sprite.sprite_frames and not f.is_in_group("fantasma")), "%d fantasmas, a cena de cada um sem o script do jogo" % fantasmas.size())
	checar(jogar.visible and absf(camera.zoom.x / hub.zoom_perto - 1.0) < 0.05 and camera.position.distance_to(hub.pentagrama.global_position + hub.desvio_intro) < 1.0, "começa perto do pentagrama com o Jogar")
	checar(fantasmas.all(func(f): return not f.visible), "os fantasmas ficam escondidos na intro")
	var do_meio = fantasmas.reduce(func(a, b): return a if a.meio().distance_to(hub.pentagrama.global_position) < b.meio().distance_to(hub.pentagrama.global_position) else b)
	checar(do_meio.pode_ir_pro_meio and do_meio.meio().distance_to(hub.pentagrama.global_position) < 20.0, "o do meio do pentagrama é sorteado, nunca cavaleiro nem caveira (%s)" % do_meio.name)
	checar(fantasmas.filter(func(f): return f.como_gente).size() == 2 and hub.get_node("ysort/fantasmas/zumbi").get_child(0).get_class() == "Node2D", "a possuída e o zumbi têm a sombra dos NPCs")
	var logo = hub.get_node("ui/logo")
	checar(logo.visible and logo.get_global_rect().end.x > 1800.0 and logo.size.x < 300.0, "a logo fica pequena no canto da intro")
	var sombra = hub.get_node("pentagrama/sombra_jogar")
	checar(sombra.visible and jogar.get_global_rect().get_center().y < hub.get_viewport_rect().size.y / 2.0, "o Jogar flutua acima do meio da tela, com a sombra no pentagrama")
	var parede = hub.get_node("ysort/paredes/parede_inferior")
	checar(parede.global_position.y > 1000.0, "a parede de baixo ordena pela base")

	jogar.pressed.emit()
	await esperar(10)
	var alguns = fantasmas.filter(func(f): return f.visible).size()
	await esperar(60 * 3)
	checar(not jogar.visible and not sombra.visible and not logo.visible and not gm.intro_hub, "o Jogar, a sombra dele e a logo somem")
	checar(absf(camera.zoom.x - hub.camera.zoom_min) < 0.01 and camera.position.distance_to(hub.camera.limite.get_center()) < 1.0 and absf(camera.rotation) < 0.001, "a câmera afasta até a vista inteira (zoom %.2f)" % camera.zoom.x)
	checar(alguns < fantasmas.size() and fantasmas.all(func(f): return f.visible and not f.escondido and f.scale.is_equal_approx(f.escala)), "os fantasmas aparecem aos poucos, primeiro os mais perto")

	# parados: não saem do lugar
	var inicio = fantasmas.map(func(f): return f.position)
	await esperar(60 * 5)
	checar(range(fantasmas.size()).all(func(i): return fantasmas[i].position == inicio[i]), "os fantasmas ficam parados")

	# depois da saída a câmera é do jogador: rodinha aproxima e o botão direito arrasta, sem sair da vista
	var roda = InputEventMouseButton.new()
	roda.button_index = MOUSE_BUTTON_WHEEL_UP
	roda.pressed = true
	for i in 3:
		root.push_input(roda, true)
	await esperar(60)
	var antes = camera.position
	var arrasto = InputEventMouseMotion.new()
	arrasto.button_mask = MOUSE_BUTTON_MASK_RIGHT
	arrasto.relative = Vector2(-300, 0)
	root.push_input(arrasto, true)
	await process_frame
	checar(camera.zoom.x > camera.zoom_min + 0.3 and camera.position.x > antes.x and camera.position == camera.limitar(camera.position, camera.zoom.x), "a rodinha dá zoom e o botão direito arrasta (zoom %.2f)" % camera.zoom.x)

	# pausa do hub: seleção de fases e créditos, sem "Como jogar" nem "Voltar ao hub"
	var pausa = hub.get_node("pausa")
	pausa.pausar()
	checar(pausa.get_node("%fases").visible and pausa.get_node("%creditos").visible and not pausa.get_node("%como_jogar").visible and not pausa.get_node("%menu").visible, "a pausa do hub tem a seleção de fases e os créditos")
	pausa.get_node("%fases").pressed.emit()
	await process_frame
	var selecao = hub.get_node("ui/selecao_fases")
	checar(not paused and not pausa.visible and selecao.visible, "Seleção de fase despausa e abre a seleção")
	var esc = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc, true)
	await process_frame
	checar(not selecao.visible and not pausa.visible and not paused, "Esc fecha a seleção sem abrir a pausa")
	hub.queue_free()
	await esperar(3)

	# voltando de uma fase (Seleção de fase da tela final): sem intro, já com a seleção aberta
	gm.abrir_selecao_fases = true
	var hub2 = load("res://scene/hub.tscn").instantiate()
	root.add_child(hub2)
	current_scene = hub2
	await esperar(3)
	checar(not hub2.get_node("ui/jogar").visible and hub2.fantasmas().all(func(f): return f.visible) and absf(hub2.get_node("camera").zoom.x - hub2.camera.zoom_min) < 0.01, "voltando de uma fase o hub já abre afastado, sem o Jogar")
	checar(hub2.get_node("ui/selecao_fases").visible and not gm.abrir_selecao_fases, "e com a seleção de fases aberta")

	print("FALHAS: ", falhas.size())
	quit(1 if falhas.size() > 0 else 0)
