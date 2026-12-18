extends SceneTree

# modo endless: montar o time, ondas de convidados, pontos, casa limpa, lotação e o fim com recorde.
# também: a campanha continua com objetivos e tutorial, e o menu escolhe o modo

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

	# campanha: sem endless, com objetivos e tutorial
	gm.endless = false
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await process_frame
	checar(house.endless == null and house.ui.painel_objetivos.visible and house.tutorial.rodando(), "campanha continua com objetivos e tutorial")
	var lista = house.ui.get_node("painel_fantasmas/lista")
	checar(lista.get_node("card_caveira").travada() and lista.get_node("card_palhaco").travada(), "na campanha caveira e palhaço começam travados")
	house.queue_free()
	await esperar(5)

	# endless: começa pausado, montando o time
	gm.endless = true
	gm.time_endless = []
	house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await process_frame
	var endless = house.endless
	var montar = endless.get_node("montar_time")
	var recorde_antes = endless.recorde()
	var vagas = montar.vagas
	checar(paused and montar.visible and vagas.size() == 11 and vagas.any(func(v): return v.nome == &"card_assassinada") and montar.get_node("%comecar").disabled, "endless começa pausado mostrando as 11 cartas pra montar o time")
	checar(not house.ui.painel_objetivos.visible and endless.get_node("placar").visible and not house.tutorial.rodando(), "endless troca os objetivos pelo placar e não tem tutorial")
	lista = house.ui.get_node("painel_fantasmas/lista")
	var caveira = vagas.filter(func(v): return v.nome == &"card_caveira")[0]
	checar(not lista.get_node("card_caveira").travada() and not lista.get_node("card_palhaco").travada() and not caveira.carta.get_node("trava").visible, "no endless caveira e palhaço vêm liberados")
	# deixa as cartas chegarem voando antes de clicar
	await esperar(90)
	for i in 6:
		montar.escolher(vagas[i])
	checar(montar.escolhidas.size() == 5 and not vagas[5].marcada and not montar.get_node("%comecar").disabled, "time fica com 5 e a sexta carta não entra")
	montar.escolher(vagas[0])
	montar.escolher(vagas[5])
	checar(montar.escolhidas.size() == 5 and not vagas[0].marcada and vagas[5].marcada, "desmarcar abre espaço pra outra")
	var time = montar.escolhidas.map(func(v): return v.nome)
	await esperar(40)
	checar(montar.voos.is_empty() and montar.particulas.size() > 0, "ícones chegam nos espaços do time e as almas sobem no fundo")
	montar.get_node("%comecar").pressed.emit()
	await esperar(70)
	var nomes = house.ui.get_node("painel_fantasmas/lista").get_children().map(func(c): return c.name)
	nomes.sort()
	time.sort()
	checar(not paused and not montar.visible and nomes == time, "Começar despausa e só o time fica no baralho %s" % [nomes])

	# pontos: susto que sobe nível vale 10 x onda
	var npc = get_nodes_in_group("npc")[0]
	npc.tomar_susto("teste", 100)
	checar(endless.pontos == 10, "susto que sobe nível dá 10 pontos (%d)" % endless.pontos)

	# onda: chega gente nova pela porta e vai pra festa
	var antes = get_nodes_in_group("npc").size()
	endless.falta_onda = 0.01
	await esperar(60 * 5)
	var depois = get_nodes_in_group("npc")
	checar(endless.onda == 2 and depois.size() == antes + endless.convidados_base + 2, "onda 2 traz %d convidados (%d -> %d)" % [endless.convidados_base + 2, antes, depois.size()])
	var porta = house.ponto_fuga.global_position
	await esperar(60 * 4)
	var novos = depois.slice(antes)
	checar(novos.all(func(n): return is_instance_valid(n) and n.global_position.distance_to(porta) > 80.0), "convidados novos saem da porta e entram na festa")

	# infarto e fuga valem pontos
	var pontos_antes = endless.pontos
	house.pontuar("morte")
	house.pontuar("fuga")
	checar(endless.pontos == pontos_antes + (300 + 100) * 2, "infarto e fuga valem 300 e 100 vezes a onda")

	# casa limpa antes da hora: bônus e a próxima onda vem logo
	for n in get_nodes_in_group("npc"):
		n.remove_from_group("npc")
		n.queue_free()
	endless.falta_onda = 100.0
	pontos_antes = endless.pontos
	await esperar(2)
	checar(endless.pontos >= pontos_antes + 99 * 2 and endless.falta_onda <= 5.0, "casa limpa dá bônus pelo tempo que sobrou e adianta a onda")
	await esperar(60 * 10)

	# lotou por tempo demais: fim com a pontuação
	endless.lotacao = 2
	endless.tempo_lotado = 0.5
	await esperar(60 * 3)
	var vitoria = house.get_node("vitoria")
	checar(vitoria.visible and vitoria.get_node("caixa/titulo").text == "A festa lotou!" and vitoria.letra.text == str(endless.pontos), "lotação acaba o endless e a tela mostra os pontos (%s)" % vitoria.letra.text)
	checar(endless.recorde() == maxi(recorde_antes, endless.pontos), "recorde salvo (%d)" % endless.recorde())
	paused = false
	house.queue_free()
	await esperar(5)

	# seleção de fases: campanha incompleta, rank de cada mapa e Infinitude liberada
	gm.fases_vencidas = []
	var menu = load("res://scene/ui/selecao_fases.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	var botao = menu.get_node("modos/endless")
	var fase_festa = menu.get_node("lista/fase_festa")
	var fase_hospital = menu.get_node("lista/fase_hospital")
	var festa = fase_festa.get_meta("cena")
	var hospital = fase_hospital.get_meta("cena")
	checar(botao.disabled and botao.get_node("cadeado").visible and not botao.tooltip_text.is_empty() and menu.get_node("modos/campanha").button_pressed, "Infinitude começa trancada com cadeado e dica")
	gm.fases_vencidas = [festa]
	gm.ranks_campanha = {festa: "A"}
	menu.abrir()
	checar(botao.disabled and not fase_festa.disabled and not fase_hospital.disabled and fase_festa.get_node("progresso").visible and fase_festa.get_node("progresso/linhas/valor").text == "Rank A" and not fase_hospital.get_node("progresso").visible, "uma fase concluída mostra seu rank e libera a segunda, mas Infinitude continua trancada")
	await process_frame
	var selo = fase_festa.get_node("progresso")
	checar(selo.get_rect().get_center().is_equal_approx(fase_festa.size / 2.0) and selo.get_theme_stylebox("panel").border_width_left == 0, "selo de conclusão centralizado e sem borda")
	gm.fases_vencidas = [festa, hospital]
	gm.ranks_campanha[hospital] = "S"
	gm.recordes_endless = {festa: 1000, hospital: 200}
	menu.abrir()
	checar(not botao.disabled and botao.button_pressed and not botao.get_node("cadeado").visible, "após vencer as duas, Infinitude é o modo padrão")
	checar(fase_festa.get_node("progresso/linhas/valor").text == "1000" and fase_hospital.get_node("progresso/linhas/valor").text == "200", "Infinitude mostra o recorde de cada mapa")
	checar(selo.anchor_left == 1.0 and selo.anchor_top == 0.0 and selo.offset_right == -36.0 and selo.offset_top == 22.0 and selo.get_theme_stylebox("panel").border_width_left == 2, "recorde conserva o canto e o estilo original")
	var texto_endless = menu.get_node("explicacao").text
	menu.get_node("modos/campanha").button_pressed = true
	checar(menu.get_node("explicacao").text != texto_endless and not menu.get_node("modos/endless").button_pressed, "trocar o modo troca a explicação")
	checar(fase_festa.get_node("progresso/linhas/valor").text == "Rank A" and fase_hospital.get_node("progresso/linhas/valor").text == "Rank S" and not fase_festa.disabled and not fase_hospital.disabled, "campanha mostra os ranks nos dois mapas e permite repetir ambos")
	menu.free()

	print("FALHAS: ", falhas.size())
	quit(1 if falhas.size() > 0 else 0)
