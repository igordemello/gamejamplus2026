extends SceneTree

# habilidades trancadas: só a de preço 0 vem liberada, segurar no menu sem sustos não compra,
# com sustos enche e compra, e a carta mostra o cadeado
var falhas: int = 0

func checar(certo: bool, texto: String) -> void:
	print(("ok   " if certo else "FALHA ") + texto)
	if not certo:
		falhas += 1

func esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame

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

	var menu = house.ui.get_node("menu_acoes")
	gm.sustos = 0
	menu.abrir(geleia, Vector2(900, 600))
	menu.bolinha = menu.centro_icone(1)
	await esperar(90)
	checar(not geleia.liberada(lambidao) and gm.sustos == 0, "sem sustos segurar não compra")
	checar(menu.tremor[1] > 0.0 and menu.carga[1] == 0.0, "sem sustos treme e não enche")

	gm.sustos = lambidao.preco + 1
	await esperar(30)
	checar(not geleia.liberada(lambidao) and menu.carga[1] > 0.2, "com sustos vai enchendo")
	await esperar(60)
	checar(geleia.liberada(lambidao) and gm.sustos == 1, "encheu: liberou e cobrou o preço")
	menu.soltar()
	checar(geleia.recarga_restante.get(lambidao, 0.0) > 0.0, "soltar logo depois de comprar já usa a ação")

	var outra = load("res://scene/geleia.tscn").instantiate()
	house.y_sort.add_child(outra)
	await esperar(1)
	checar(not outra.liberada(outra.acoes[1]), "cada fantasma compra a sua")

	var carta = house.ui.get_node("painel_fantasmas/lista/card_geleia")
	var linhas = carta.get_node("habilidades").get_children()
	checar(not linhas[0].get_child(0) is TextureRect and linhas[1].get_child(0) is TextureRect, "carta mostra o cadeado só na trancada")

	print("FALHAS: %d" % falhas)
	quit(falhas)
