extends SceneTree

# modo endless: montar o time, ondas de convidados, pontos, casa limpa, lotação e o fim com recorde.
# a economia incremental: saldo e preços inflados, combo, crítico, bônus de combo, marcos, renda dos fantasmas,
# cartas sem limite ficando mais caras e o multiplicador subindo com onda e morte.
# também: a campanha continua com objetivos e tutorial (e com os valores de sempre), e o menu escolhe o modo.
# o guia da Infinitude (abre sozinho na primeira partida do slot, pelo botão e pela pausa) e a renda na carta

var falhas: Array = []

func checar(ok: bool, texto: String) -> void:
	print(("OK   " if ok else "FALHA ") + texto)
	if not ok:
		falhas.append(texto)

func _initialize() -> void:
	call_deferred("rodar")

# o som foi pedido ao som.gd e o arquivo dele carrega
func tocou(gm, nome: String) -> bool:
	return gm.som.ultima_vez.has(nome) and load(gm.som.PASTA + gm.som.SONS[nome][0]) != null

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
	var morcego_campanha = lista.get_node("card_morcego")
	checar(gm.sustos == gm.SUSTOS_INICIAIS and morcego_campanha.custo == morcego_campanha.custo_base and morcego_campanha.restantes == 5 and morcego_campanha.get_node("restam").text == "restam 5", "na campanha saldo, preço e usos não mudam")
	var npc_campanha = get_nodes_in_group("npc")[0]
	npc_campanha.tomar_susto("teste", 100)
	checar(gm.sustos == gm.SUSTOS_INICIAIS + 1, "na campanha o susto dá 1 moeda")
	checar(not morcego_campanha.get_node("renda").visible, "na campanha a carta não mostra renda")
	var pausa_campanha = house.get_node("pausa")
	pausa_campanha.pausar()
	checar(pausa_campanha.get_node("%como_jogar").visible, "na campanha o Como jogar continua (tutorial)")
	pausa_campanha.despausar()
	house.queue_free()
	await esperar(5)

	# endless: começa pausado, montando o time
	gm.endless = true
	gm.time_endless = []
	# como num slot que nunca jogou a Infinitude
	gm.guia_endless_visto = false
	house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await process_frame
	var endless = house.endless
	var montar = endless.get_node("montar_time")
	var recorde_antes = endless.recorde()
	var vagas = montar.vagas
	checar(paused and montar.visible and vagas.size() == 11 and vagas.any(func(v): return v.nome == &"card_assassinada") and montar.get_node("%comecar").disabled, "endless começa pausado mostrando as 11 cartas pra montar o time")
	checar(not house.ui.painel_objetivos.visible and endless.get_node("placar").visible and not house.tutorial.rodando(), "endless troca os objetivos pelo placar e não tem tutorial")
	# guia da Infinitude: abre sozinho por cima do montar time, explicando o que muda
	var guia = endless.get_node("guia")
	checar(guia.visible and guia.aberto and guia.layer > montar.layer and paused and guia.paginas.size() == 6, "a primeira partida do slot abre o guia por cima do montar time (%d páginas)" % guia.paginas.size())
	var tudo = " ".join(guia.paginas.map(func(p): return p[0] + " " + p[1] + " " + p[2]))
	checar(tudo.contains("5 minutos") and tudo.contains("20 pessoas") and tudo.contains("15 segundos") and tudo.contains("5 fantasmas") and tudo.contains("1,5") and tudo.contains("1,1") and tudo.contains("CRÍTICO x5") and tudo.contains("6 segundos") and tudo.contains("embaixo do preço") and tudo.contains("3.000") and tudo.contains("2, 4 e 6"), "o guia usa os números do endless")
	checar(guia.get_node("%campanha").text.begins_with("Na campanha:") and guia.get_node("%voltar").disabled, "cada página diz como é na campanha; na primeira não dá pra voltar")
	guia.avancar()
	checar(guia.pagina == 0 and guia.get_node("%texto").visible_ratio == 1.0, "o primeiro clique no meio do texto mostra a página inteira")
	guia.avancar()
	checar(guia.pagina == 1 and not guia.get_node("%voltar").disabled, "o segundo passa de página")
	guia.voltar()
	checar(guia.pagina == 0, "e dá pra voltar")
	var esc = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc, true)
	await process_frame
	checar(not guia.aberto and paused and montar.visible and not house.get_node("pausa").visible, "Esc fecha o guia e continua montando o time (pausado, sem abrir a pausa)")
	checar(gm.guia_endless_visto and gm.slots[gm.slot_ativo].get("guia_endless", false), "o slot lembra que viu o guia")
	montar.get_node("%como_funciona").pressed.emit()
	checar(guia.aberto and paused, "o Como funciona? do montar time reabre o guia")
	for i in 20:
		guia.avancar()
	checar(not guia.aberto and paused and montar.visible, "passar todas as páginas fecha o guia")
	await esperar(20)
	checar(not guia.visible, "o guia some")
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
	# pela pausa, o Como jogar abre o guia, que devolve o jogo despausado ao fechar
	var pausa = house.get_node("pausa")
	pausa.pausar()
	checar(pausa.get_node("%como_jogar").visible, "no endless a pausa tem Como jogar")
	pausa.get_node("%como_jogar").pressed.emit()
	checar(guia.aberto and paused and not pausa.visible, "Como jogar abre o guia com o jogo pausado")
	guia.fechar()
	checar(not paused, "fechar o guia volta pro jogo")
	await esperar(20)

	# economia inflada: saldo inicial x10 e preços x12, carta sem limite
	var ui = house.ui
	var carta = house.ui.get_node("painel_fantasmas/lista").get_child(0)
	checar(endless.escala_precos > endless.escala_moedas and gm.sustos == gm.SUSTOS_INICIAIS * endless.escala_moedas and carta.custo == carta.custo_base * endless.escala_precos and carta.restantes > 1000 and carta.get_node("restam").text == "sem limite", "saldo x%d e preço da carta x%d, sem limite de compras (%d, %d)" % [endless.escala_moedas, endless.escala_precos, gm.sustos, carta.custo])
	# renda passiva na carta, crescendo com o multiplicador
	var texto_renda = "renda +%d a cada %ds" % [endless.renda_de(carta.tier), roundi(endless.intervalo_renda)]
	checar(carta.get_node("renda").visible and carta.get_node("renda").text == texto_renda, "a carta mostra a renda (%s)" % carta.get_node("renda").text)
	endless.subir_multiplicador(3.0)
	await esperar(2)
	checar(carta.renda_mostrada == endless.renda_de(carta.tier) and carta.get_node("renda").text.contains("+%d " % endless.renda_de(carta.tier)) and carta.tween_renda != null and carta.tween_renda.is_running(), "a renda da carta sobe com o multiplicador e pula (%s)" % carta.get_node("renda").text)
	endless.multiplicador = 1.0
	await esperar(2)
	var preco_antes = carta.custo
	gm.sustos = 100000
	carta.comprou()
	checar(carta.custo == roundi(carta.custo_base * endless.escala_precos * endless.crescimento_carta) and carta.get_node("restam").text == "comprou 1" and gm.sustos == 100000 - preco_antes, "comprar encarece a carta (%d -> %d)" % [preco_antes, carta.custo])
	checar(gm.numero(999) == "999" and gm.numero(1234) == "1.23K" and gm.numero(45678) == "45.6K" and gm.numero(999999) == "999K" and gm.numero(1500000) == "1.50M", "números grandes formatados")

	# pontos e moedas: susto que sobe nível vale 100 pontos e 8 moedas (vezes multiplicador e combo)
	var m = endless.moedas_por_susto
	checar(m < endless.escala_moedas, "o susto rende menos que a escala (%d)" % m)
	endless.chance_critico = 0.0
	endless.critico_por_combo = 0.0
	gm.sustos = 0
	ui.sincronizar_saldos()
	for nome in ["moeda", "endless_critico", "endless_combo", "endless_marco"]:
		gm.som.ultima_vez.erase(nome)
	var npc = get_nodes_in_group("npc")[0]
	npc.tomar_susto("teste", 100)
	checar(endless.pontos == 100 and gm.sustos == m and endless.combo == 1, "susto que sobe nível dá 100 pontos e %d moedas (%d, %d)" % [m, endless.pontos, gm.sustos])
	checar(ui.saldo_susto.voando == m and ui.saldo_susto.mostrado == 0, "as moedas voam levando o valor: o saldo ainda não somou")
	await esperar(100)
	checar(ui.saldo_susto.voando == 0 and ui.saldo_susto.mostrado == m and ui.saldo_susto.valor.text == str(m), "chegaram e o saldo correu até o valor (%s)" % ui.saldo_susto.valor.text)
	checar(tocou(gm, "moeda"), "as moedas chegando tocam o moeda.mp3")
	# combo: o segundo susto seguido vale mais
	var outro = get_nodes_in_group("npc")[1]
	outro.tomar_susto("teste", 100)
	checar(endless.combo == 2 and gm.sustos == m + roundi(m * 1.15) and endless.pontos == 100 + roundi(100 * 1.15), "combo x2: moedas e pontos x1.15 (%d, %d)" % [gm.sustos, endless.pontos])
	await esperar(5)
	checar(endless.get_node("%combo").modulate.a > 0.0 and endless.get_node("%combo_texto").text == "COMBO x2", "o combo aparece na tela")
	# crítico: x5 com clarão
	endless.chance_critico = 1.0
	endless.chance_critico_maxima = 1.0
	var antes = gm.sustos
	var terceiro = get_nodes_in_group("npc")[2]
	terceiro.tomar_susto("teste", 100)
	checar(gm.sustos - antes == roundi(m * endless.mult_combo() * endless.mult_critico) and endless.clarao > 0.5, "crítico multiplica por %d e acende a tela (+%d)" % [endless.mult_critico, gm.sustos - antes])
	checar(tocou(gm, "endless_critico"), "o crítico toca o ka-ching (endless critico.mp3)")
	endless.chance_critico = 0.0
	# combo que acaba grande paga bônus
	endless.combo = 6
	endless.tempo_combo = 0.01
	antes = gm.sustos
	await esperar(3)
	checar(endless.combo == 0 and gm.sustos - antes == roundi(36 * m * endless.multiplicador / 2.0), "combo x6 acabando paga o bônus (+%d)" % (gm.sustos - antes))
	checar(tocou(gm, "endless_combo"), "o bônus de combo toca o endless combo.mp3")
	# com o susto rendendo menos, completa até o primeiro marco
	endless.creditar(maxi(endless.valor_marco(0) - endless.ganho_total, 0), 0)
	checar(endless.marco >= 1, "passou do marco de %d moedas (%d ganhas)" % [endless.valor_marco(0), endless.ganho_total])
	checar(tocou(gm, "endless_marco"), "o marco toca a fanfarra (endless marco.mp3)")
	# habilidade trancada: preço inflado que cresce
	checar(endless.preco_habilidade(1) == endless.escala_precos, "habilidade custa %d moedas de morte" % endless.escala_precos)
	endless.liberou_habilidade(10, Vector2.ZERO)
	checar(endless.preco_habilidade(1) == roundi(endless.escala_precos * endless.crescimento_habilidade), "e a próxima sai mais cara")
	# renda: fantasma na casa pinga moedas sozinho
	var cavaleiro = load("res://scene/cavaleiro.tscn").instantiate()
	house.y_sort.add_child(cavaleiro)
	cavaleiro.global_position = house.get_node("level/pontos_armadura/armadura1").global_position
	endless.intervalo_renda = 0.5
	antes = gm.sustos
	await esperar(40)
	checar(endless.renda_por_tier == [0, 3, 5, 8] and gm.sustos - antes >= endless.renda_de(cavaleiro.tier), "fantasma na casa rende moedas sozinho (+%d)" % (gm.sustos - antes))
	cavaleiro.prender(100.0)
	await esperar(5)
	antes = gm.sustos
	await esperar(60)
	checar(gm.sustos == antes, "preso não rende")
	cavaleiro.queue_free()
	endless.intervalo_renda = 6.0
	await esperar(5)

	# onda: chega gente nova pela porta e vai pra festa
	antes = get_nodes_in_group("npc").size()
	endless.falta_onda = 0.01
	await esperar(60 * 5)
	var depois = get_nodes_in_group("npc")
	checar(endless.onda == 2 and depois.size() == antes + endless.convidados_base + 2, "onda 2 traz %d convidados (%d -> %d)" % [endless.convidados_base + 2, antes, depois.size()])
	checar(is_equal_approx(endless.multiplicador, endless.mult_por_onda), "a onda multiplica moedas e pontos (%s)" % gm.multiplicador(endless.multiplicador))
	var porta = house.ponto_fuga.global_position
	await esperar(60 * 4)
	var novos = depois.slice(antes)
	checar(novos.all(func(n): return is_instance_valid(n) and n.global_position.distance_to(porta) > 80.0), "convidados novos saem da porta e entram na festa")

	# infarto e fuga valem pontos (o combo já esfriou); a morte sobe o multiplicador
	endless.combo = 0
	var pontos_antes = endless.pontos
	var mult = endless.multiplicador
	house.pontuar("morte")
	house.pontuar("fuga")
	checar(endless.pontos == pontos_antes + roundi(3000 * mult) + roundi(1000 * mult * endless.mult_por_morte), "infarto e fuga valem 3000 e 1000 vezes o multiplicador")
	checar(is_equal_approx(endless.multiplicador, mult * endless.mult_por_morte), "a morte sobe o multiplicador")

	# casa limpa antes da hora: bônus e a próxima onda vem logo
	for n in get_nodes_in_group("npc"):
		n.remove_from_group("npc")
		n.queue_free()
	pontos_antes = endless.pontos
	antes = gm.sustos
	endless.falta_onda = 100.0
	await esperar(2)
	checar(endless.pontos >= pontos_antes + 99 * 100 and endless.falta_onda <= 5.0 and gm.sustos > antes, "casa limpa dá bônus em pontos e moedas pelo tempo que sobrou e adianta a onda")
	await esperar(60 * 10)

	# lotou por tempo demais: fim com a pontuação
	endless.lotacao = 2
	endless.tempo_lotado = 0.5
	await esperar(60 * 3)
	var vitoria = house.get_node("vitoria")
	checar(vitoria.visible and vitoria.get_node("caixa/titulo").text == "A festa lotou!" and vitoria.letra.text == gm.numero(endless.pontos), "lotação acaba o endless e a tela mostra os pontos (%s)" % vitoria.letra.text)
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
	checar(fase_festa.get_node("progresso/linhas/valor").text == "1.00K" and fase_hospital.get_node("progresso/linhas/valor").text == "200", "Infinitude mostra o recorde de cada mapa")
	checar(selo.anchor_left == 1.0 and selo.anchor_top == 0.0 and selo.offset_right == -36.0 and selo.offset_top == 22.0 and selo.get_theme_stylebox("panel").border_width_left == 2, "recorde conserva o canto e o estilo original")
	var texto_endless = menu.get_node("explicacao").text
	menu.get_node("modos/campanha").button_pressed = true
	checar(menu.get_node("explicacao").text != texto_endless and not menu.get_node("modos/endless").button_pressed, "trocar o modo troca a explicação")
	checar(fase_festa.get_node("progresso/linhas/valor").text == "Rank A" and fase_hospital.get_node("progresso/linhas/valor").text == "Rank S" and not fase_festa.disabled and not fase_hospital.disabled, "campanha mostra os ranks nos dois mapas e permite repetir ambos")
	menu.free()

	print("FALHAS: ", falhas.size())
	quit(1 if falhas.size() > 0 else 0)
