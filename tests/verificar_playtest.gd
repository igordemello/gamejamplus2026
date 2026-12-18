extends SceneTree

# bugs do playtest: cão preso entre a parede e o quarto, tempo da tela final, ímã x câmera,
# vaso do corredor (levitar e área dele), diabrete no quarto roxo e câmera no vaso do tutorial.
# também: interruptores de luz, etiqueta do tipo nas cartas e seleção de fases (com a segunda trancada)

var falhas: Array = []

func checar(ok: bool, texto: String) -> void:
	print(("OK   " if ok else "FALHA ") + texto)
	if not ok:
		falhas.append(texto)

func _initialize() -> void:
	call_deferred("rodar")

func esperar(quadros: int) -> void:
	for i in quadros:
		await physics_frame

func rodar() -> void:
	await process_frame
	var gm = root.get_node("GameManager")
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await process_frame
	# 6) passo do vaso no tutorial: a câmera chega perto do vaso da seta, que sai de baixo do painel
	var cam = house.camera
	house.tutorial.avancar()
	await esperar(60)
	var vaso_seta = house.tutorial.alvo
	var na_tela = (vaso_seta.global_position - cam.position) * cam.zoom.x
	checar(cam.zoom_alvo >= cam.zoom_aproximar and cam.position.distance_to(cam.limitar(vaso_seta.global_position, cam.zoom.x)) < 20.0, "câmera foi até o vaso do tutorial (%s, vaso a %s do meio da tela)" % [vaso_seta.name, na_tela])
	checar(house.tutorial.passos.any(func(p): return "nível 4 de medo" in p.texto), "texto do infarto fala do nível 4 de medo")
	house.tutorial.terminar()
	await esperar(10)
	var area = house.ui.get_node("area_jogo")
	var cards = house.ui.get_node("painel_fantasmas/lista")

	# 0) arte do Casa.aseprite: cada camada é um Sprite2D com a base no lugar (o (0, 0) dela fica em (112, -57))
	var Fase = load("res://addons/fase_aseprite/fase_aseprite.gd")
	var level = house.get_node("level")
	var camadas = Fase.dados("res://assets/aseprite/Casa.aseprite").camadas
	var no_base = func(c):
		var no = level.get_node(Fase.pai_de(c)).find_child(c.nome, true, false)
		return no is Sprite2D and no.texture.get_height() == c.h and (no.scale != Vector2.ONE or no.position + Vector2(0, no.get_meta("acima_da_base", 0)) == Vector2(112 + c.x, -57 + c.y + c.h))
	checar(camadas.size() > 15 and camadas.all(no_base), "as %d camadas do Casa.aseprite viraram sprites com a base no lugar" % camadas.size())
	checar(level.get_node("ysort/objetos/livro1").position.y > level.get_node("ysort/moveis/mesa_escritorio").position.y, "livros na frente da mesa do escritório")

	# 1) cão: a faixa entre a parede e o quarto agora é quarto (proibido pro cão)
	var card_cao = cards.get_node("card_cao")
	checar(house.comodo_em(Vector2(250, 465)) == "quarto", "faixa da parede esquerda é quarto")
	checar(not area.pode_soltar_em(card_cao, Vector2(250, 465)), "cão não cabe na faixa da parede")
	checar(house.comodo_em(Vector2(510, 990)) == "quarto2" and house.comodo_em(Vector2(785, 790)) == "quarto2", "cantos do quarto2 são quarto2")
	# cão no corredor, perto do quarto: passeia 40 s sem entrar em quarto e morde quem passa perto
	var cao = load("res://scene/cao.tscn").instantiate()
	house.y_sort.add_child(cao)
	cao.global_position = Vector2(600, 600)
	var entrou = false
	for i in 40 * 60:
		await physics_frame
		if house.comodo_proibido(cao.global_position, cao.comodos_proibidos):
			entrou = true
	checar(not entrou, "cão passeando nunca entra no quarto (%s)" % cao.global_position)
	var npc = house.y_sort.get_node("convidados/gotica")
	npc.global_position = cao.global_position + Vector2(80, 0)
	npc.atordoar(3.0)
	var comodo_cao = house.comodo_em(cao.global_position)
	checar(house.comodo_em(npc.global_position) == comodo_cao, "npc no mesmo lugar do cão")
	var mordeu = cao.mastigar()
	await esperar(60)
	checar(mordeu and cao.sprite.animation != &"parado", "cão vai morder (%s)" % cao.sprite.animation)

	# 3) ímã: arrastar com o botão direito move a câmera e não cancela; clique direito cancela; rodinha dá zoom
	var poder = house.ui.poder
	poder.restante = 0.0
	poder.comecar()
	var meio = Vector2(960, 800)
	var aperta = InputEventMouseButton.new()
	aperta.button_index = MOUSE_BUTTON_RIGHT
	aperta.pressed = true
	aperta.position = meio
	aperta.global_position = meio
	root.push_input(aperta, true)
	var antes = cam.position
	for i in 5:
		var mexe = InputEventMouseMotion.new()
		mexe.button_mask = MOUSE_BUTTON_MASK_RIGHT
		mexe.relative = Vector2(-40, 0)
		mexe.position = meio
		mexe.global_position = meio
		root.push_input(mexe, true)
	var solta = aperta.duplicate()
	solta.pressed = false
	root.push_input(solta, true)
	await process_frame
	checar(poder.ativo(), "ímã continua ativo depois de arrastar a câmera")
	checar(cam.position != antes, "câmera andou com o ímã ativo (%s -> %s)" % [antes, cam.position])
	var zoom_antes = cam.zoom_alvo
	var roda = aperta.duplicate()
	roda.button_index = MOUSE_BUTTON_WHEEL_UP
	root.push_input(roda, true)
	await process_frame
	checar(poder.ativo() and cam.zoom_alvo > zoom_antes, "rodinha dá zoom com o ímã ativo")
	root.push_input(aperta, true)
	root.push_input(solta, true)
	await process_frame
	checar(not poder.ativo(), "clique direito sem arrastar cancela o ímã")

	# 5) o vaso do corredor levita e assusta quem está no pedaço de corredor dele, não o escritório do lado
	var vaso = house.y_sort.get_node("vasos/vaso_corredor")
	checar(vaso.is_in_group("levitavel") and vaso.has_method("ser_pego"), "vaso do corredor é levitável")
	var no_corredor = house.y_sort.get_node("convidados/psicopata")
	var no_escritorio = house.y_sort.get_node("convidados/crianca")
	no_corredor.global_position = Vector2(1550, 730)
	no_escritorio.global_position = Vector2(1350, 374)
	var barras = [no_corredor.barra_susto + no_corredor.nivel_medo * 100, no_escritorio.barra_susto + no_escritorio.nivel_medo * 100]
	vaso.aplicar_susto()
	checar(no_corredor.barra_susto + no_corredor.nivel_medo * 100 > barras[0], "vaso do corredor assusta quem está no corredor dele")
	# o medo cai sozinho: "não assustou" é não ter subido
	checar(no_escritorio.barra_susto + no_escritorio.nivel_medo * 100 <= barras[1], "vaso do corredor não assusta o escritório")

	# 4) diabrete no canto do quarto2 com gente descansando no meio: vai num objeto que pega eles
	for n in get_nodes_in_group("npc"):
		n.global_position = Vector2(2000, 2000)
	var perto = [house.y_sort.get_node("convidados/atleta"), house.y_sort.get_node("convidados/hippie")]
	perto[0].global_position = Vector2(620, 950)
	perto[1].global_position = Vector2(680, 960)
	var diabrete = load("res://scene/diabrete.tscn").instantiate()
	house.y_sort.add_child(diabrete)
	diabrete.global_position = Vector2(775, 1000)
	var objeto = diabrete.melhor_objeto()
	checar(objeto != null and perto.all(func(n): return objeto.global_position.distance_to(n.global_position) <= diabrete.raio_quebra), "diabrete escolhe objeto perto de quem está no quarto2 (%s)" % (objeto.name if objeto else "nenhum"))

	# 7) interruptores: um por cômodo; segurando o do quarto2, apaga a luz e assusta só quem está lá
	var interruptores = get_nodes_in_group("interruptor")
	var comodos = interruptores.map(func(i): return i.comodo.name)
	checar(interruptores.size() == house.regionsHouse.size() and comodos.all(func(c): return comodos.count(c) == 1), "um interruptor em cada cômodo %s" % [comodos])
	checar(interruptores.all(func(i): return i.get_parent().is_in_group("parede") and not i.get_parent().y_sort_enabled), "interruptores desenhados junto das respectivas paredes")
	var fora = house.y_sort.get_node("convidados/psicopata")
	fora.global_position = Vector2(1250, 900)
	var medo_de = func(n): return n.barra_susto + n.nivel_medo * 100
	var antes_dentro = medo_de.call(perto[0])
	var antes_fora = medo_de.call(fora)
	var interruptor = interruptores.filter(func(i): return i.comodo.name == "quarto2")[0]
	checar(interruptor.efeito_comodo.get_parent() == level.get_node("efeitos_interruptores") and not house.y_sort.is_ancestor_of(interruptor.efeito_comodo), "o efeito do cômodo fica acima do ysort")
	interruptor.ligar()
	var apagou = false
	for i in 70:
		await process_frame
		apagou = apagou or house.get_node("level/luzes/quarto_roxo").tempo_apagada > 0.0
	interruptor.desligar()
	checar(apagou, "interruptor apaga a luz do quarto2")
	checar(medo_de.call(perto[0]) > antes_dentro, "interruptor assusta quem está no quarto2")
	checar(medo_de.call(fora) <= antes_fora, "interruptor do quarto2 não assusta a cozinha")

	# 8) cartas: a etiqueta do tipo (a arte dele, com o nome escrito) no canto de cima, acima do nome
	var faixas = load("res://scripts/etiqueta_tipo.gd").FAIXAS
	var faixas_ok = true
	for carta in cards.get_children():
		var etiqueta = carta.get_node("etiqueta")
		faixas_ok = faixas_ok and etiqueta.texture.atlas == faixas[carta.tipo] and etiqueta.get_node("nome").text == load("res://scripts/fantasma.gd").NOME_TIPO[carta.tipo] and etiqueta.get_global_rect().position.y < carta.get_node("nome").get_global_rect().position.y
	checar(faixas_ok, "etiqueta do tipo com a arte e o nome dele, no canto de cima e acima do nome, em todas as cartas")

	# 9) seleção de fases: cada fase aponta pra uma cena que existe, Voltar fecha
	var menu = load("res://scene/ui/selecao_fases.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.abrir()
	var fases = menu.get_node("lista").get_children().filter(func(f): return f.has_meta("cena"))
	checar(fases.size() >= 1 and fases.all(func(f): return ResourceLoader.exists(f.get_meta("cena")) and f.pressed.get_connections().size() > 0), "cada fase leva pra uma cena que existe")
	# a segunda fase fica trancada até vencer a primeira; liberar_fases (pra testar) destranca
	var vencidas = gm.fases_vencidas
	gm.fases_vencidas = []
	menu.atualizar_travas()
	var trancada = fases[1].disabled and fases[1].get_node("trava").visible
	gm.liberar_fases = true
	menu.atualizar_travas()
	checar(trancada and not fases[1].disabled and not fases[1].get_node("trava").visible, "a segunda fase fica trancada até vencer a primeira, e liberar_fases destranca")
	gm.liberar_fases = false
	gm.fases_vencidas = [fases[0].get_meta("cena")]
	menu.atualizar_travas()
	checar(not fases[1].disabled, "vencer a primeira destranca a segunda")
	gm.fases_vencidas = vencidas
	menu.get_node("voltar").pressed.emit()
	checar(not menu.visible, "Voltar fecha a seleção")
	menu.free()

	# 2) tempo do fim: acabou o relógio, mostra o limite e não o tempo de quem ainda saía
	house.tempo_partida = house.tempo_limite + 25.0
	for n in get_nodes_in_group("npc"):
		n.queue_free()
	await esperar(5)
	house.terminar()
	for i in 120:
		await process_frame
	var texto = house.get_node("vitoria").get_node("%tempo").text
	checar(texto == "Tempo: 18:00", "tempo da tela final (%s)" % texto)

	# 10) escolher a fase passa pela tela de carregamento: a casa vira a cena atual e a tela some sozinha
	# como no jogo, a casa de antes já saiu quando o menu carrega a fase
	house.queue_free()
	await process_frame
	var menu2 = load("res://scene/ui/selecao_fases.tscn").instantiate()
	root.add_child(menu2)
	current_scene = menu2
	await process_frame
	var cena_fase = menu2.get_node("lista").get_children().filter(func(f): return f.has_meta("cena"))[0].get_meta("cena")
	menu2.jogar(cena_fase)
	var tela = root.get_node_or_null("carregando")
	checar(tela != null, "a tela de carregamento aparece")
	# o limite é em tempo de verdade: no headless os quadros voam e a thread lê do disco no ritmo dela
	var limite = Time.get_ticks_msec() + 30000
	while is_instance_valid(tela) and Time.get_ticks_msec() < limite:
		await process_frame
	checar(not is_instance_valid(tela) and current_scene and current_scene.scene_file_path == cena_fase, "carregou a fase e a tela sumiu")

	print("FALHAS: ", falhas.size())
	quit(1 if falhas.size() > 0 else 0)
