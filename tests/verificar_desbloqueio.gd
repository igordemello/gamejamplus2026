extends SceneTree

# habilidades trancadas: só a de preço 0 vem liberada, segurar o clique sem moedas de morte não compra,
# com moedas de morte enche e compra, a compra vale pra fase e a carta mostra o cadeado
var falhas: int = 0

func checar(certo: bool, texto: String) -> void:
	print(("ok   " if certo else "FALHA ") + texto)
	if not certo:
		falhas += 1

func esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame

# segura o clique no segundo ícone (o menu segue o fantasma, então o mouse vai junto)
func segurar(menu, quadros: int) -> void:
	for i in quadros:
		menu.mouse_tela = menu.position + menu.centro_icone(1)
		await process_frame

func clique(menu, apertou: bool) -> InputEventMouseButton:
	var ev = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = apertou
	ev.position = menu.position + menu.centro_icone(1)
	return ev

func _initialize() -> void:
	await process_frame
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await esperar(5)
	var gm = root.get_node("GameManager")

	var geleia = load("res://scene/geleia.tscn").instantiate()
	geleia.position = get_nodes_in_group("npc")[0].global_position + Vector2(40, 0)
	house.y_sort.add_child(geleia)
	await esperar(2)
	var comer = geleia.acoes[0]
	var lambidao = geleia.acoes[1]
	checar(geleia.liberada(comer) and not geleia.liberada(lambidao), "só a primeira ação da geleia vem liberada")
	geleia.executar(lambidao)
	checar(geleia.recarga_restante.get(lambidao, 0.0) == 0.0, "ação trancada não executa")

	var carta = house.ui.get_node("painel_fantasmas/lista/card_geleia")
	var linhas = carta.get_node("habilidades").get_children()
	checar(not linhas[0].get_child(0) is TextureRect and linhas[1].get_child(0) is TextureRect, "carta mostra o cadeado só na trancada")

	var menu = house.ui.get_node("menu_acoes")
	gm.moedas_morte = 0
	menu.abrir(geleia, Vector2(900, 600))
	menu.segurando = lambidao
	await segurar(menu, 90)
	checar(not geleia.liberada(lambidao) and gm.moedas_morte == 0, "sem moedas de morte segurar não compra")
	checar(menu.tremor[1] > 0.0 and menu.carga[1] == 0.0, "sem moedas de morte treme e não enche")

	gm.moedas_morte = lambidao.preco + 1
	await segurar(menu, 30)
	checar(not geleia.liberada(lambidao) and menu.carga[1] > 0.2, "com moedas de morte vai enchendo")
	await segurar(menu, 60)
	checar(geleia.liberada(lambidao) and gm.moedas_morte == 1, "encheu: liberou e cobrou o preço")
	menu._input(clique(menu, false))
	checar(geleia.recarga_restante.get(lambidao, 0.0) == 0.0 and menu.visible, "soltar depois de comprar não usa a ação")
	menu._input(clique(menu, true))
	checar(geleia.recarga_restante.get(lambidao, 0.0) > 0.0 and not menu.visible, "clicar de novo usa e fecha o menu")

	var outra = load("res://scene/geleia.tscn").instantiate()
	house.y_sort.add_child(outra)
	await esperar(1)
	checar(outra.liberada(outra.acoes[1]), "a próxima geleia da fase já vem com ela liberada")
	checar(not linhas[1].get_child(0).visible, "o cadeado da carta some depois de liberar")

	print("FALHAS: %d" % falhas)
	quit(falhas)
