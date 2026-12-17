extends SceneTree

# janela de moradores: uma linha por convidado, emoji do nível de medo, acompanha os objetivos,
# clique abre a ficha com zoom, e quem morreu ou fugiu fica apagado e não responde ao clique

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

func clicar(botao: Control) -> void:
	for apertado in [true, false]:
		var ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = apertado
		ev.position = botao.get_global_rect().get_center()
		ev.global_position = ev.position
		root.push_input(ev, true)
		await process_frame

func rodar() -> void:
	await process_frame
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await process_frame
	house.tutorial.terminar()
	await esperar(60)
	var janela = house.ui.get_node("moradores")
	var linhas = janela.get_node("%grade").get_children()
	var npcs = get_nodes_in_group("npc")
	checar(linhas.size() == npcs.size() and npcs.size() == 10, "uma linha por convidado (%d linhas, %d npcs)" % [linhas.size(), npcs.size()])
	checar(janela.get_node("%contagem").text == "(10)", "contagem dos que estão na festa (%s)" % janela.get_node("%contagem").text)

	# acompanha o painel de objetivos
	var objetivos = house.ui.painel_objetivos
	house.ui.abrir_objetivos(true)
	await esperar(60)
	var aberto_y = janela.position.y
	checar(absf(aberto_y - (objetivos.get_global_rect().end.y + janela.margem)) < 2.0, "fica embaixo dos objetivos (%.0f, objetivos até %.0f)" % [aberto_y, objetivos.get_global_rect().end.y])
	house.ui.abrir_objetivos(false)
	await esperar(60)
	checar(janela.position.y < aberto_y - 50.0, "sobe quando os objetivos fecham (%.0f -> %.0f)" % [aberto_y, janela.position.y])
	house.ui.abrir_objetivos(true)
	await esperar(60)
	checar(absf(janela.position.y - aberto_y) < 2.0, "desce de volta quando abrem (%.0f)" % janela.position.y)

	# começa aberta, não fecha sozinha (os objetivos fecham), e o botão fecha e reabre
	checar(janela.aberto and janela.abertura == 1.0, "começa aberta")
	checar(is_equal_approx(janela.scale.x, janela.escala), "na escala menor (%.2f)" % janela.scale.x)
	var altura_aberta = janela.size.y
	await esperar(roundi(house.ui.tempo_objetivos * 60.0) + 60)
	checar(janela.aberto and not house.ui.objetivos_abertos, "não fecha sozinha (os objetivos sim)")
	await clicar(janela.get_node("%botao"))
	await esperar(20)
	checar(not janela.aberto and janela.abertura == 0.0 and not janela.get_node("%recorte").visible, "o botão fecha")
	checar(janela.size.y < altura_aberta / 3.0, "fechada sobra a barra do título (%.0f de %.0f)" % [janela.size.y, altura_aberta])
	await clicar(janela.get_node("%botao"))
	await esperar(20)
	checar(janela.aberto and janela.abertura == 1.0, "o botão reabre")

	# emoji do nível de medo
	var linha = linhas[0]
	var npc = linha.npc
	npc.nivel_medo = 3
	await esperar(2)
	checar(linha.emoji.texture == load("res://scripts/npc.gd").emoji(3), "emoji muda com o nível de medo")

	# clique abre a ficha com zoom
	var lore = house.get_node("lore")
	house.ui.abrir_objetivos(true)
	await esperar(15)
	await clicar(linha.botao)
	await esperar(5)
	checar(lore.aberto and lore.npc == npc and house.camera.focando, "clique abre a ficha do npc e a câmera foca nele")
	checar(linha.botao.button_pressed, "a linha do npc aberto fica marcada")
	await esperar(20)
	checar(not janela.aberto, "a janela fecha com a ficha aberta")
	checar(not house.ui.objetivos_abertos, "os objetivos fecham com a ficha aberta")
	# reabrindo com a ficha aberta, trocar pela janela não fecha a ficha
	janela.abrir(true)
	await esperar(15)
	var outra = linhas[1]
	await clicar(outra.botao)
	await esperar(5)
	checar(lore.aberto and lore.npc == outra.npc, "clicar em outra linha troca a ficha")
	lore.fechar()
	await esperar(20)
	checar(janela.aberto, "fechando a ficha, reabre (estava aberta antes)")
	checar(house.ui.objetivos_abertos, "fechando a ficha, os objetivos reabrem (estavam abertos antes)")
	# fechada antes da ficha (clique no npc do mapa), continua fechada depois
	janela.abrir(false)
	house.ui.abrir_objetivos(false)
	await esperar(20)
	lore.abrir(outra.npc)
	await esperar(20)
	lore.fechar()
	await esperar(20)
	checar(not janela.aberto, "fechada antes da ficha, continua fechada depois")
	checar(not house.ui.objetivos_abertos, "objetivos fechados antes da ficha continuam fechados depois")

	# morreu: apaga, "Morreu" por cima e o clique não faz nada
	npc.nivel_medo = 4
	npc.infartar()
	await esperar(30)
	checar(linha.estado == "", "infartando ainda não conta como morto")
	await esperar(150)
	checar(linha.estado == "Morreu" and linha.rotulo.visible and linha.rotulo.text == "Morreu" and linha.botao.disabled, "morto: Morreu por cima e desabilitado")
	checar(linha.retrato.modulate.a < 0.5, "morto fica apagado")
	await esperar(200)
	janela.abrir(true)
	await esperar(15)
	await clicar(linha.botao)
	await esperar(5)
	checar(not lore.aberto, "clicar no morto não abre nada")

	# fugiu
	var fujao = linhas[2]
	fujao.npc.sair_da_festa()
	await esperar(5)
	checar(fujao.estado == "Fugiu" and fujao.rotulo.text == "Fugiu" and fujao.botao.disabled, "fugiu: Fugiu por cima e desabilitado")
	await esperar(60)
	janela.abrir(true)
	await esperar(15)
	await clicar(fujao.botao)
	await esperar(5)
	checar(not lore.aberto, "clicar no que fugiu não abre nada")
	checar(janela.get_node("%contagem").text == "(8)", "contagem desce (%s)" % janela.get_node("%contagem").text)

	# inimigo que chega entra no fim da lista
	house.chamar_inimigo(2)
	await esperar(10)
	linhas = janela.get_node("%grade").get_children()
	checar(linhas.size() == 11 and linhas[-1].npc.is_in_group("inimigo"), "o policial entra na lista (%d linhas)" % linhas.size())

	# fantasmas: o mesmo quadro, embaixo dos moradores, só existe com fantasma na casa
	var lista = house.ui.get_node("lista_fantasmas")
	checar(not lista.visible, "sem fantasma a lista de fantasmas não aparece")
	var morcego = load("res://scene/morcego.tscn").instantiate()
	morcego.position = house.y_sort.to_local(linhas[4].npc.global_position + Vector2(0, -40))
	house.y_sort.add_child(morcego)
	await esperar(60)
	var linhas_f = lista.get_node("%grade").get_children()
	checar(lista.visible and lista.aberto and linhas_f.size() == 1, "o primeiro fantasma faz a lista surgir aberta (%d linhas)" % linhas_f.size())
	checar(linhas_f.size() == 1 and linhas_f[0].nome.text == "Morcego" and linhas_f[0].icone.texture != null, "a linha tem o nome e o desenho da carta")
	checar(absf(lista.position.y - (janela.get_global_rect().end.y + lista.margem)) < 2.0 and is_equal_approx(lista.scale.x, lista.escala), "fica embaixo dos moradores, na mesma escala")
	var cam = house.camera
	var onde = morcego.global_position
	await clicar(linhas_f[0].botao)
	await esperar(90)
	checar(cam.position.distance_to(cam.limitar(onde, cam.zoom.x)) < 40.0, "clique leva a câmera até o fantasma")
	# a mesma regra da ficha dos moradores
	lore.abrir(linhas[5].npc)
	await esperar(20)
	checar(not lista.aberto, "a lista de fantasmas fecha com a ficha aberta")
	lore.fechar()
	await esperar(20)
	checar(lista.aberto, "fechando a ficha, reabre (estava aberta antes)")
	lista.abrir(false)
	await esperar(20)
	lore.abrir(linhas[5].npc)
	await esperar(20)
	lore.fechar()
	await esperar(20)
	checar(not lista.aberto, "fechada antes da ficha, continua fechada depois")
	lista.abrir(true)
	await esperar(20)
	await esperar(roundi(house.ui.tempo_objetivos * 60.0))
	checar(lista.aberto, "não fecha sozinha")
	morcego.remove_from_group("fantasma")
	morcego.queue_free()
	await esperar(40)
	checar(not lista.visible, "sem fantasma de novo, some")

	print("\n%d falha(s)" % falhas.size())
	quit(1 if falhas.size() > 0 else 0)
