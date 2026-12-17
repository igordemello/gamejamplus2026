extends SceneTree

# Pessoa Possuída: carta, nascer em cima de quem tem sanidade baixa, Atacar, Manipular e Cantar
var falhas: int = 0
var house

func checar(certo: bool, texto: String) -> void:
	print(("ok   " if certo else "FALHA ") + texto)
	if not certo:
		falhas += 1

func esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame

# espera até a condição valer (ou acabar os quadros)
func ate(condicao: Callable, quadros: int) -> bool:
	for i in quadros:
		if condicao.call():
			return true
		await process_frame
	return condicao.call()

func centro_desenho(npc) -> Vector2:
	return npc.sprite.global_position + npc.sprite.offset * npc.sprite.global_scale

func _initialize() -> void:
	await process_frame
	house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await esperar(10)
	house.tutorial.terminar()
	await esperar(2)
	var gm = root.get_node("GameManager")
	var area = house.ui.get_node("area_jogo")
	var card = house.ui.get_node("painel_fantasmas/lista/card_possuida")
	var npcs = get_nodes_in_group("npc").filter(func(n): return not n.marcado)

	# ---------- carta
	checar(card.custo == 2 and card.paga_morte and card.mortes_para_liberar == 2 and card.restantes == 1 and card.tier == 3 and card.tipo == 1, "carta: 2 moedas de morte, libera com 2 mortes, um uso, tier 3, poltergeist")
	checar(card.requisito().contains("50 de sanidade"), "requisito na carta: " + card.requisito())

	# ---------- só nasce em cima de quem tem sanidade baixa (marcado também: a marca passa pra outro)
	var marcados = get_nodes_in_group("npc").filter(func(n): return n.marcado)
	var vitima = marcados[0] if not marcados.is_empty() else npcs[0]
	checar(not area.pode_soltar_em(card, centro_desenho(vitima)), "sanidade cheia: não dá pra soltar em cima")
	vitima.sanidade = 40.0
	checar(area.pode_soltar_em(card, centro_desenho(vitima)), "sanidade 40: dá")
	checar(not area.pode_soltar_em(card, vitima.global_position + Vector2(200, 0)), "no chão vazio não dá")
	area._process(0.0)
	checar(not vitima.em_destaque, "sem arrastar, nada de anel")
	card.force_drag(card, Control.new())
	await esperar(2)
	checar(vitima.branco != null and vitima.branco.visible and (npcs[1].branco == null or not npcs[1].branco.visible), "arrastando a carta, quem dá pra possuir fica esbranquiçado")
	root.gui_cancel_drag()
	await esperar(2)
	checar(not vitima.branco.visible, "largou a carta: volta ao normal")

	# solta com o mouse em cima dela (no headless o mouse fica parado: ela vai até ele)
	gm.moedas_morte = 5
	var antes = house.npcs_no_comeco
	var mortes_antes = gm.mortes
	var mouse = house.get_global_mouse_position()
	vitima.global_position += mouse - centro_desenho(vitima)
	vitima.atordoar(1.0)
	await esperar(1)
	vitima.global_position += mouse - centro_desenho(vitima)
	checar(area.pode_soltar(card), "com o mouse em cima dela, pode soltar")
	area._drop_data(Vector2.ZERO, card)
	checar(gm.moedas_morte == 3 and card.restantes == 0, "cobrou 2 moedas de morte e acabou o único uso")
	var achou = await ate(func(): return not get_nodes_in_group("fantasma").is_empty(), 200)
	var possuida = get_nodes_in_group("fantasma")[0] if achou else null
	checar(possuida != null and possuida.global_position.distance_to(mouse) < 80.0, "a possuída sai do pentagrama em cima dela")
	await esperar(20)
	checar(not is_instance_valid(vitima) and house.npcs_no_comeco == antes and gm.mortes == mortes_antes + 1, "o convidado vira a possuída e conta como morte")
	checar(not marcados.is_empty() and house.marcados_mortos == 1 and not house.marcado_escapou, "possuiu um marcado: conta como marcado morto")
	if possuida == null:
		print("FALHAS: %d" % (falhas + 1))
		quit(1)
		return
	for acao in possuida.acoes:
		house.liberadas[possuida.chave_de(possuida.scene_file_path, acao)] = true
	var atacar = possuida.acoes[0]
	var manipular = possuida.acoes[1]
	var cantar = possuida.acoes[2]
	checar(possuida.liberada(atacar) and manipular.preco > 0 and cantar.preco > 0, "Atacar vem liberado, os outros têm preço")

	# ---------- Atacar: pelas costas, 3 facadas, quem vê se assusta
	npcs = get_nodes_in_group("npc").filter(func(n): return not n.marcado)
	# o maior cômodo
	var sala = house.regionsHouse[0]
	var maior = 0.0
	for r in house.regionsHouse:
		var contorno = r.navigation_polygon.get_outline(0)
		var caixa = Rect2(contorno[0], Vector2.ZERO)
		for p in contorno:
			caixa = caixa.expand(p)
		if caixa.get_area() > maior:
			maior = caixa.get_area()
			sala = r
	var meio = house.ponto_na_casa(possuida.centro_do_comodo(sala))
	var b = npcs[0]
	var c = npcs[1]
	var d = npcs[2]
	# todo mundo longe e parado (os marcados também), menos quem o teste usa
	for npc in get_nodes_in_group("npc"):
		npc.atordoar(20.0)
		npc.global_position = house.ponto_na_casa(meio + Vector2(0, 900))
	b.global_position = meio
	b.sprite.flip_h = false
	c.global_position = house.ponto_na_casa(meio + Vector2(90, 30))
	possuida.global_position = house.ponto_na_casa(meio + Vector2(-160, 40))
	await esperar(2)
	b.atordoar(0.0)
	b.tempo_stun = 0.0
	var san_b = b.sanidade
	var san_c = c.sanidade
	var san_d = d.sanidade
	possuida.executar(atacar)
	checar(possuida.alvo == b and possuida.etapa == possuida.Etapa.IndoAtacar, "Atacar vai atrás do mais perto")
	await esperar(10)
	# ela anda no _physics_process: um quadro de tela a mais, sem física, não pode parar a animação
	possuida.animar(1.0 / 144.0)
	checar(possuida.sprite.animation == &"andar" and possuida.sprite.is_playing(), "indo atrás dele, toca a animação de andar")
	await ate(func(): return possuida.etapa == possuida.Etapa.Atacando, 600)
	checar(possuida.etapa == possuida.Etapa.Atacando and possuida.sprite.animation == &"ataque", "chegou e começa a animação de ataque")
	# o desenho dele olha pra direita sem flip: ela tem que estar do outro lado
	checar((possuida.global_position.x < b.global_position.x) == (not b.sprite.flip_h), "chegou pelas costas dele")
	checar(possuida.sprite.sprite_frames.get_frame_count(&"ataque") == 24, "ataque com 24 quadros (8-10 três vezes, 11-14 duas)")
	await ate(func(): return possuida.etapa == possuida.Etapa.Livre, 300)
	checar(possuida.facadas == 3 and b.sanidade < san_b, "três facadas nele (sanidade %.0f -> %.0f)" % [san_b, b.sanidade])
	checar(c.sanidade < san_c and d.sanidade == san_d, "quem viu do lado se assusta, quem está longe não")
	checar(possuida.recarga_restante.get(atacar, 0.0) > 15.0, "gastou a recarga de 20")

	# ---------- o corpo cai pro lado que tem chão
	var perto_parede = meio
	while not house.eh_parede(perto_parede + Vector2(30, 0)):
		perto_parede.x += 5.0
	var antes_parede = possuida.global_position
	possuida.global_position = perto_parede
	possuida.sprite.flip_h = false
	checar(possuida.frente() == -1.0 and possuida.lado_da_queda() == -1.0, "de costas pra parede, o corpo cai pra frente")
	possuida.global_position = house.ponto_na_casa(meio)
	checar(possuida.lado_da_queda() == 1.0, "com chão dos dois lados, cai pra trás")
	possuida.global_position = antes_parede

	# ---------- Manipular
	for npc in npcs:
		npc.atordoar(0.0)
		npc.tempo_stun = 0.0
	var e = c
	e.global_position = house.ponto_na_casa(possuida.global_position + Vector2(120, 0))
	b.global_position = house.ponto_na_casa(meio + Vector2(0, 900))
	var nivel_e = e.nivel_medo
	possuida.executar(manipular)
	checar(possuida.etapa == possuida.Etapa.IndoConversar and possuida.alvo == e, "Manipular vai conversar com o mais perto")
	await ate(func(): return possuida.hospedeiro != null, 600)
	checar(possuida.hospedeiro == e, "depois da conversa troca de corpo")
	checar(not e.visible and not e.is_in_group("npc") and e.is_in_group("possuido"), "o convidado some e sai da festa por enquanto")
	checar(possuida.global_position.distance_to(e.global_position) < 1.0 and possuida.sprite.sprite_frames.has_animation(&"ataque"), "no lugar dele, com o desenho e as animações dela")
	checar(not possuida.manipular(), "no corpo provisório não manipula de novo")
	await esperar(40)
	var corpo = possuida.corpo
	checar(is_instance_valid(corpo) and absf(absf(corpo.rotation) - PI / 2.0) < 0.05, "o corpo dela fica caído no chão")
	checar(corpo.get_parent() == house.efeitos_chao and not house.eh_parede(corpo.global_position + Vector2(signf(corpo.rotation) * 60.0, 0)), "deitado no chão (efeitos_chao), sem atravessar parede")
	var f = d
	f.atordoar(0.0)
	f.tempo_stun = 0.0
	var san_f = f.sanidade
	f.global_position = corpo.global_position + Vector2(30, 0)
	await esperar(3)
	var depois = f.sanidade
	await esperar(30)
	checar(depois < san_f and f.sanidade == depois, "quem passa perto do corpo se assusta, uma vez só")
	f.global_position = house.ponto_na_casa(meio + Vector2(0, 900))
	# no corpo dele, ataca com a animação de ataque dela
	b.atordoar(0.0)
	b.tempo_stun = 0.0
	b.global_position = house.ponto_na_casa(possuida.global_position + Vector2(90, 0))
	possuida.recarga_restante[atacar] = 0.0
	possuida.executar(atacar)
	var atacou = await ate(func(): return possuida.sprite.animation == &"ataque", 300)
	checar(atacou and possuida.hospedeiro == e, "no corpo dele ataca com a animação de ataque dela")
	await ate(func(): return possuida.hospedeiro == null, 1500)
	checar(e.visible and e.is_in_group("npc") and not e.is_in_group("possuido"), "acabaram os 20 s: o convidado volta")
	checar(e.nivel_medo == nivel_e + 1, "com um nível a mais de medo (%d -> %d)" % [nivel_e, e.nivel_medo])
	checar(not is_instance_valid(corpo) and e.global_position.distance_to(possuida.global_position) > 1.0, "ela volta pro corpo dela")

	# ---------- Cantar
	possuida.global_position = meio
	for npc in npcs:
		if is_instance_valid(npc) and npc.is_in_group("npc"):
			npc.atordoar(0.0)
			npc.tempo_stun = 0.0
	possuida.recarga_restante[atacar] = 0.0
	possuida.executar(cantar)
	checar(possuida.etapa == possuida.Etapa.Cantando, "Cantar sai correndo")
	var andou = 0.0
	var ultimo = possuida.global_position
	var correndo = false
	for i in 900:
		await process_frame
		if i == 20:
			possuida.animar(1.0 / 144.0)
			correndo = possuida.sprite.animation == &"andar" and possuida.sprite.is_playing() and possuida.sprite.speed_scale > 2.0
		andou += possuida.global_position.distance_to(ultimo)
		ultimo = possuida.global_position
		if possuida.etapa != possuida.Etapa.Cantando:
			break
	checar(andou > 400.0, "correu pela casa (%.0f px)" % andou)
	checar(correndo, "correndo, toca o andar acelerado")
	checar(possuida.cantados.size() > 0, "assustou %d pessoas pelo caminho" % possuida.cantados.size())
	await esperar(2)
	checar(possuida.descanso > 35.0, "depois descansa a recarga inteira")
	var parada = possuida.global_position
	possuida.executar(atacar)
	checar(possuida.etapa == possuida.Etapa.Livre and possuida.recarga_restante[atacar] > 0.0, "descansando não ataca")
	await esperar(120)
	checar(possuida.global_position == parada, "descansando fica parada")
	possuida.descanso = 0.0
	possuida.recarga_restante[atacar] = 0.0

	# ---------- sai da casa no corpo de alguém (capturada): devolve o corpo
	var g = get_nodes_in_group("npc").filter(func(n): return not n.is_in_group("inimigo"))[0]
	g.atordoar(0.0)
	g.tempo_stun = 0.0
	g.global_position = house.ponto_na_casa(possuida.global_position + Vector2(100, 0))
	possuida.manipular()
	await ate(func(): return possuida.hospedeiro != null, 600)
	var corpo2 = possuida.corpo
	possuida.queue_free()
	await esperar(2)
	checar(is_instance_valid(g) and g.visible and g.is_in_group("npc") and not is_instance_valid(corpo2), "capturada no corpo de alguém: ele volta e o corpo some")

	print("FALHAS: %d" % falhas)
	quit(falhas)
