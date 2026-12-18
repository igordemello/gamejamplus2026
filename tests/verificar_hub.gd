extends SceneTree

# o hub: a intro em ordem (escuro clareando, pentagrama se desenhando com as velas surgindo, o Jogar se formando
# de faíscas e a logo), perto do pentagrama com o Jogar e a sombra dele, a saída (câmera afasta, fantasmas aparecem),
# os fantasmas parados no lugar da cena, a conversa com eles (a da caveira abre a seleção de fases), a pausa
# e a volta de uma fase sem intro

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
	gm.fases_vencidas = []
	gm.intro_hub = true

	var hub = load("res://scene/hub.tscn").instantiate()
	root.add_child(hub)
	current_scene = hub
	await esperar(3)
	var camera: Camera2D = hub.get_node("camera")
	var jogar: Button = hub.get_node("ui/jogar")
	var fantasmas = hub.fantasmas()
	checar(fantasmas.size() == 12 and fantasmas.all(func(f): return f.sprite.sprite_frames and not f.is_in_group("fantasma")), "%d fantasmas, a cena de cada um sem o script do jogo" % fantasmas.size())

	# a intro em ordem
	var fade = hub.get_node("ui/fade")
	var simbolo = hub.get_node("pentagrama/simbolo")
	var velas = hub.get_node("ysort/velas").get_children()
	var logo = hub.get_node("ui/logo")
	var invocacao = hub.get_node("ui/jogar/invocacao")
	checar(fade.visible and fade.modulate.a > 0.9 and not simbolo.visible and velas.all(func(v): return not v.visible) and not jogar.visible and not logo.visible, "a intro começa no escuro, só com o chão")
	await esperar(int((hub.duracao_fade + 0.3 + hub.duracao_desenho / 2.0) * 60))
	var surgidas = velas.filter(func(v): return v.visible).size()
	checar(not fade.visible and simbolo.visible and simbolo.frame > 0 and simbolo.frame < simbolo.hframes - 1 and surgidas > 0 and surgidas < velas.size() and not jogar.visible, "o pentagrama se desenha e as velas vão surgindo (quadro %d, %d velas)" % [simbolo.frame, surgidas])
	await esperar(int((hub.duracao_desenho / 2.0 + 0.35 + invocacao.duracao / 2.0) * 60))
	checar(simbolo.frame == simbolo.hframes - 1 and velas.all(func(v): return v.visible) and hub.brasas.emitting, "trava no último quadro, com todas as velas e as brasas")
	checar(jogar.visible and invocacao.progresso > 0.0 and invocacao.progresso < 1.0 and invocacao.faiscas.size() > 0 and jogar.mouse_filter == Control.MOUSE_FILTER_IGNORE and not logo.visible, "o Jogar se forma de faíscas, ainda sem dar pra apertar (%.2f)" % invocacao.progresso)
	await esperar(int(invocacao.duracao / 2.0 * 60) + 10)
	checar(invocacao.progresso == 1.0 and jogar.mouse_filter == Control.MOUSE_FILTER_STOP and logo.visible, "formado, o Jogar fica clicável e a logo aparece")
	await esperar(60)

	checar(jogar.visible and absf(camera.zoom.x / hub.zoom_perto - 1.0) < 0.05 and camera.position.distance_to(hub.pentagrama.global_position + hub.desvio_intro) < 1.0, "começa perto do pentagrama com o Jogar")
	checar(fantasmas.all(func(f): return not f.visible), "os fantasmas ficam escondidos na intro")
	var do_meio = fantasmas.reduce(func(a, b): return a if a.meio().distance_to(hub.pentagrama.global_position) < b.meio().distance_to(hub.pentagrama.global_position) else b)
	checar(do_meio.pode_ir_pro_meio and do_meio.meio().distance_to(hub.pentagrama.global_position) < 20.0, "o do meio do pentagrama é sorteado, nunca cavaleiro nem caveira (%s)" % do_meio.name)
	var assassinada = hub.get_node("ysort/fantasmas/assassinada")
	var crianca = hub.get_node("ysort/fantasmas/crianca")
	checar(fantasmas.filter(func(f): return f.como_gente).size() == 4 and hub.get_node("ysort/fantasmas/zumbi").get_child(0).get_class() == "Node2D" and assassinada.voa and assassinada.get_child(0).get_class() == "Node2D" and crianca.voa and crianca.get_child(0).get_class() == "Node2D", "a possuída, o zumbi, a assassinada e a criança têm a sombra dos NPCs")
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

	# pausa do hub: só os créditos, sem "Como jogar", "Voltar ao hub" nem seleção de fases
	var pausa = hub.get_node("pausa")
	pausa.pausar()
	checar(pausa.get_node_or_null("%fases") == null and pausa.get_node("%creditos").visible and not pausa.get_node("%como_jogar").visible and not pausa.get_node("%menu").visible, "a pausa do hub tem os créditos e não tem mais a seleção de fases")
	pausa.despausar()

	# conversa: a câmera chega no fantasma, a carta dele aparece do outro lado e as falas passam letra por letra
	var dialogo = hub.get_node("ui/dialogo")
	var selecao = hub.get_node("ui/selecao_fases")
	var dados_dialogos = JSON.parse_string(FileAccess.get_file_as_string("res://assets/dialogos.json"))
	for fantasma in fantasmas:
		var dados = dados_dialogos[String(fantasma.name)]
		checar(dados.dialogos.has(Array(dialogo.sortear_falas(String(fantasma.name), false))), "diálogo normal do JSON: %s" % fantasma.name)
		if fantasma.pode_ir_pro_meio:
			checar(dados.dialogos_meio.has(Array(dialogo.sortear_falas(String(fantasma.name), true))), "diálogo do meio do JSON: %s" % fantasma.name)
	checar(dialogo.sortear_falas("inexistente", false) == PackedStringArray([""]), "personagem sem diálogo tem a fala vazia")
	checar(dialogo.sortear_falas("caveira", true) == PackedStringArray([""]), "lista vazia tem a fala vazia")
	var falante = hub.do_meio
	hub.conversar(falante)
	await esperar(maxi(60, ceili(dialogo.texto.text.length() / dialogo.velocidade_texto * 60.0) + 2))
	var carta = dialogo.carta
	var tela = hub.get_viewport_rect().size
	var na_tela = (falante.meio() - camera.get_screen_center_position()) * camera.zoom + tela / 2.0
	checar(dialogo.visible and camera.focando and absf(camera.zoom.x - camera.zoom_foco) < 0.05 and na_tela.y < tela.y - 290.0, "clicar no fantasma dá zoom nele, acima da caixa")
	checar(carta != null and carta.cena.resource_path == falante.scene_file_path and (na_tela.x < tela.x / 2.0) == (dialogo.lugar_carta.position.x > tela.x / 2.0), "a carta dele aparece na outra metade da tela (%s)" % dialogo.nome.text)
	var cadeados = carta.trancadas.values().filter(func(l): return l.get_node("cadeado").visible)
	checar(not carta.get_node("trava").visible and cadeados.is_empty() and not carta.is_processing(), "a carta vem sem trava e sem cadeado nas habilidades")
	var primeira_fala = dialogo.falas[0] if dialogo.falas[0] != "" else "..."
	checar(falante.destacado and dados_dialogos[String(falante.name)].dialogos_meio.has(Array(dialogo.falas)) and dialogo.texto.text == primeira_fala and dialogo.seta.visible, "o do meio do pentagrama fala o diálogo do meio, com contorno")
	var passa = InputEventAction.new()
	passa.action = "ui_accept"
	passa.pressed = true
	for i in range(1, dialogo.falas.size()):
		root.push_input(passa, true)
		await esperar(5)
		checar(dialogo.texto.text == dialogo.falas[i] and dialogo.texto.visible_characters < dialogo.texto.text.length() and not dialogo.seta.visible, "espaço passa a fala e ela vem letra por letra")
		root.push_input(passa, true)
		await esperar(2)
		checar(dialogo.texto.visible_characters == dialogo.texto.text.length() and dialogo.aberto, "no meio da fala, mostra ela inteira")
	root.push_input(passa, true)
	await esperar(60)
	checar(not dialogo.visible and not camera.focando and not selecao.visible, "a última fala fecha a conversa e a câmera volta, sem abrir a seleção")

	# a da caveira leva pra seleção de fases (só lendo até o fim: Esc no meio só fecha)
	var caveira = hub.get_node("ysort/fantasmas/caveira")
	var esc = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	hub.conversar(caveira)
	await esperar(10)
	root.push_input(esc, true)
	await esperar(30)
	checar(not dialogo.visible and not selecao.visible and not pausa.visible and not paused, "Esc no meio da conversa fecha ela, sem seleção nem pausa")
	hub.conversar(caveira)
	await esperar(30)
	checar(dados_dialogos.caveira.dialogos.has(Array(dialogo.falas)) and dialogo.nome.text == "Caveira", "a caveira fala o diálogo normal do JSON")
	for i in dialogo.falas.size():
		checar(dialogo.texto.text == dialogo.falas[i] and not selecao.visible, "fala %d da caveira antes de abrir a seleção" % (i + 1))
		if dialogo.letras < dialogo.texto.text.length():
			checar(dialogo.texto.visible_characters < dialogo.texto.text.length(), "a fala vem letra por letra")
			root.push_input(passa, true)
			await esperar(2)
			checar(dialogo.texto.visible_characters == dialogo.texto.text.length() and dialogo.aberto, "no meio da fala, mostra ela inteira")
		root.push_input(passa, true)
		await esperar(5)
	await esperar(30)
	checar(not dialogo.visible and selecao.visible, "a conversa da caveira abre a seleção de fases")
	root.push_input(esc, true)
	await process_frame
	checar(not selecao.visible and not pausa.visible and not paused, "Esc fecha a seleção sem abrir a pausa")
	hub.queue_free()
	await esperar(3)

	# voltando após concluir a campanha: sem intro, nove presos e três personagens livres
	gm.fases_vencidas = gm.FASES_CAMPANHA.duplicate()
	var hub2 = load("res://scene/hub.tscn").instantiate()
	root.add_child(hub2)
	current_scene = hub2
	await esperar(3)
	checar(not hub2.get_node("ui/jogar").visible and hub2.fantasmas().all(func(f): return f.visible) and absf(hub2.get_node("camera").zoom.x - hub2.camera.zoom_min) < 0.01, "voltando de uma fase o hub já abre afastado, sem o Jogar")
	checar(not hub2.get_node("ui/selecao_fases").visible, "a seleção depende de conversar novamente com o Caveira")
	var presentes = hub2.get_node("ysort/fantasmas").get_children().filter(func(f): return f.visible)
	var presos = presentes.filter(func(f): return f.prisao != null)
	presos.sort_custom(func(a, b): return a.prisao.lugar.x < b.prisao.lugar.x)
	var livres = presentes.filter(func(f): return f.prisao == null)
	checar(presos.size() == 9 and livres.size() == 3 and livres.all(func(f): return f.name in [&"caveira", &"cavaleiro", &"cavaleiro2"]), "o Caveira e os cavaleiros ficam livres, os outros nove presos")
	checar(hub2.do_meio == null and presos.all(func(f): return f.prisao.lugar == hub2.posicoes_presos[f.name]), "presos espalhados nas laterais e abaixo do pentagrama vazio")
	checar(presos.all(func(f): return f.prisao.permanente and f.prisao.visible and f.sprite.material.get_shader_parameter("cinza") == 1.0), "cada preso usa a marca permanente cinza do policial")
	var dialogo2 = hub2.get_node("ui/dialogo")
	for personagem in livres:
		checar(Array(dialogo2.sortear_falas(String(personagem.name), false)) == dados_dialogos[String(personagem.name)].dialogos_pos_campanha[0], "diálogo pós-campanha de " + String(personagem.name))
	for personagem in presos:
		checar(Array(dialogo2.sortear_falas(String(personagem.name), false)) == dados_dialogos[String(personagem.name)].dialogos_preso[0], "diálogo de preso de " + String(personagem.name))
	hub2.conversar(presos[0])
	checar(dialogo2.aberto and dialogo2.fantasma == presos[0], "presos continuam clicáveis e conversam")
	dialogo2.fechar(true)
	await esperar(32 * 60)
	checar(presos.all(func(f): return is_instance_valid(f.prisao) and f.prisao.visible), "as correntes do hub não expiram com o tempo")
	hub2.conversar(hub2.get_node("ysort/fantasmas/caveira"))
	dialogo2.fechar(true)
	checar(hub2.get_node("ui/selecao_fases").visible and hub2.get_node("ui/selecao_fases/modos/endless").button_pressed, "conversa pós-campanha abre a Infinitude por padrão")
	gm.fases_vencidas = []
	gm.slot_alterado.emit()
	await process_frame
	checar(hub2.fantasmas().size() >= 10 and hub2.fantasmas().all(func(f): return f.visible and f.prisao == null) and hub2.do_meio != null and hub2.get_node("prisoes").get_child_count() == 0, "trocar para um slot sem campanha concluída restaura os fantasmas livres e o sorteio")
	gm.fases_vencidas = gm.FASES_CAMPANHA.duplicate()
	gm.slot_alterado.emit()
	checar(hub2.get_node("prisoes").get_child_count() == 9 and hub2.do_meio == null, "recarregar o slot concluído restaura nove prisões sem duplicar")

	print("FALHAS: ", falhas.size())
	quit(1 if falhas.size() > 0 else 0)
