extends SceneTree

# moedas de susto e de morte: o canto (moedas grandes em cima, estatísticas e relógio do mesmo tamanho embaixo),
# a moeda voando do npc até o saldo (o número só sobe quando ela chega), o infarto dando moeda de morte,
# os tier 3 pagos em moeda de morte, o baralho em ordem de tier e o GameManager.sem_inimigos
var falhas: int = 0

func checar(certo: bool, texto: String) -> void:
	print(("ok   " if certo else "FALHA ") + texto)
	if not certo:
		falhas += 1

# o som foi pedido ao som.gd e o arquivo dele carrega
func tocou(gm, nome: String) -> bool:
	return gm.som.ultima_vez.has(nome) and load(gm.som.PASTA + gm.som.SONS[nome][0]) != null

func esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame

func ate(condicao: Callable, quadros: int) -> bool:
	for i in quadros:
		if condicao.call():
			return true
		await process_frame
	return condicao.call()

func _initialize() -> void:
	await process_frame
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await esperar(10)
	house.tutorial.terminar()
	await esperar(2)
	var gm = root.get_node("GameManager")
	var ui = house.ui
	var contadores = ui.get_node("contadores")

	# ---------- o canto
	var linhas = contadores.get_children().map(func(n): return n.name)
	checar(linhas == [&"moedas", &"estatisticas", &"relogio"], "linhas: moedas, estatísticas, relógio")
	var moedas = contadores.get_node("moedas")
	checar(moedas.get_child(0).name == &"morte" and moedas.get_child(1).name == &"susto", "moeda de morte primeiro, de susto do lado")
	var alturas = [moedas.size.y, contadores.get_node("estatisticas").size.y, contadores.get_node("relogio").size.y]
	checar(alturas[0] > alturas[1] and is_equal_approx(alturas[1], alturas[2]), "moedas maiores, estatísticas e relógio do mesmo tamanho %s" % [alturas])

	# ---------- subir de nível: a moeda voa e só conta quando chega
	var npc = get_nodes_in_group("npc")[0]
	var antes = gm.sustos
	gm.som.ultima_vez.erase("moeda")
	npc.subir_nivel()
	await esperar(2)
	checar(gm.sustos == antes + 1 and gm.total_sustos == 1, "subiu de nível: +1 moeda de susto e +1 na estatística")
	checar(ui.saldo_susto.voando == 1 and ui.saldo_susto.valor.text == str(antes), "a moeda está voando e o saldo ainda não mudou")
	checar(ui.get_children().any(func(n): return n.get_script() == ui.MOEDA), "tem moeda voando na tela")
	await esperar(80)
	checar(ui.saldo_susto.voando == 0 and ui.saldo_susto.valor.text == str(antes + 1), "chegou: o saldo soma")
	checar(tocou(gm, "moeda"), "chegou: tocou o tilintar (moeda.mp3)")
	checar(not ui.get_children().any(func(n): return n.get_script() == ui.MOEDA), "a moeda some depois do estouro")

	# ---------- infarto: moeda de morte (e as de susto)
	antes = gm.sustos
	npc.infartar()
	var morreu = await ate(func(): return gm.mortes == 1, 900)
	checar(morreu and gm.moedas_morte == 1 and gm.sustos == antes + 1 + npc.bonus_infarto, "infarto: +1 moeda de morte e %d de susto" % (1 + npc.bonus_infarto))
	checar(ui.saldo_morte.voando == 1, "a moeda de morte voa")
	await esperar(90)
	checar(ui.saldo_morte.valor.text == "1" and ui.saldo_morte.voando == 0, "a moeda de morte chegou no saldo")

	# ---------- baralho por tier; o tier 3 também custa moeda de susto (caveira 10, palhaço 11, possuída 12)
	var lista = ui.get_node("painel_fantasmas/lista")
	var tiers = lista.get_children().map(func(c): return c.tier)
	var ordem = tiers.duplicate()
	ordem.sort()
	checar(tiers == ordem, "baralho em ordem de tier %s" % [tiers])
	var caveira = lista.get_node("card_caveira")
	var morcego = lista.get_node("card_morcego")
	checar(not caveira.paga_morte and caveira.get_node("icone_custo").texture == morcego.get_node("icone_custo").texture, "tier 3 mostra a moeda de susto no custo")
	checar(caveira.custo == 10 and lista.get_node("card_palhaco").custo == 11 and lista.get_node("card_possuida").custo == 12, "caveira 10, palhaço 11, possuída 12 sustos")
	checar(lista.get_node("card_possuida").mortes_para_liberar == 2, "a possuída libera com 2 mortes")
	gm.mortes = 2
	gm.moedas_morte = 50
	gm.sustos = caveira.custo - 1
	await esperar(2)
	checar(caveira.disabled and not morcego.disabled, "sem moeda de susto o tier 3 não compra (com moeda de morte sobrando)")
	gm.sustos = caveira.custo + 5
	await esperar(2)
	checar(not caveira.disabled, "com moeda de susto compra")
	gm.som.ultima_vez.erase("moeda_gastar")
	caveira.comprou()
	await esperar(2)
	checar(tocou(gm, "moeda_gastar"), "comprar toca as moedas saindo (moeda gastar.mp3)")
	checar(gm.sustos == 5 and gm.moedas_morte == 50 and ui.saldo_susto.vermelho > 0.0, "cobrou em moeda de susto e o saldo pisca vermelho")
	# uma carta que pague com morte (Fantasma.paga_com_morte) cobra a outra moeda
	caveira.paga_morte = true
	caveira.comprou()
	await esperar(2)
	checar(gm.moedas_morte == 50 - caveira.custo and gm.sustos == 5 and ui.saldo_morte.vermelho > 0.0, "paga_com_morte cobra em moeda de morte")
	caveira.paga_morte = false
	ui.sem_moedas(false)
	checar(ui.saldo_susto.tremida == 1.0, "faltou moeda: o saldo treme")

	# ---------- sem inimigos: o policial (2 mortes) chega, some com a flag e o padre não vem mais
	var veio = await ate(func(): return not get_nodes_in_group("inimigo").is_empty(), 30)
	checar(veio, "com 2 mortes chega o policial")
	gm.sem_inimigos = true
	await esperar(3)
	checar(get_nodes_in_group("inimigo").is_empty(), "sem_inimigos: ele some")
	gm.mortes = 6
	await esperar(10)
	checar(get_nodes_in_group("inimigo").is_empty(), "sem_inimigos: o padre e o cientista não chegam")
	gm.sem_inimigos = false

	print("FALHAS: %d" % falhas)
	quit(falhas)
