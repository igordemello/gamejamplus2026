extends SceneTree

# os inimigos chegam com 2, 4 e 6 mortes, uma vez cada. o policial prende o fantasma mais perto por 20 s
# (parado, cinza, sem ações), o padre tira 25 da barra de quem está no círculo dele e o cientista suga
# o fantasma. godot --headless --path . --fixed-fps 60 --script res://tests/verificar_inimigos.gd

var falhas: int = 0

func _initialize() -> void:
	call_deferred("verificar")

func checar(condicao: bool, mensagem: String) -> void:
	print(("OK: " if condicao else "FALHOU: ") + mensagem)
	if not condicao:
		falhas += 1

# espera até a condição valer ou o tempo (de jogo) acabar
func esperar(segundos: float, ate: Callable) -> void:
	for i in int(segundos * 60.0):
		if ate.call():
			return
		await physics_frame

func verificar() -> void:
	await process_frame
	var gm = root.get_node("GameManager")
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await process_frame
	var npcs = get_nodes_in_group("npc")
	checar(npcs.size() == 10 and get_nodes_in_group("inimigo").is_empty(), "a festa começa com 10 convidados e nenhum inimigo")

	var chegaram = []
	for mortes in [1, 2, 3, 4, 5, 6, 6]:
		gm.mortes = mortes
		house.registrar_morte(npcs[0])
		chegaram.append(get_nodes_in_group("inimigo").size())
	checar(chegaram == [0, 1, 1, 2, 2, 3, 3], "policial com 2, padre com 4, cientista com 6, cada um uma vez (%s)" % str(chegaram))
	var por_nome = {}
	for inimigo in get_nodes_in_group("inimigo"):
		por_nome[inimigo.dados_lore().nome] = inimigo
		inimigo.restante = 999.0
	var policial = por_nome["Policial"]
	var padre = por_nome["Padre"]
	var cientista = por_nome["Cientista"]
	var tipos = load("res://scripts/fantasma.gd").Tipo
	checar([policial.fraqueza, padre.fraqueza, cientista.fraqueza] == [tipos.Espectro, tipos.Demonio, tipos.Aparicao], "fraquezas: Espectro, Demônio e Aparição")
	await esperar(1.0, func(): return policial.navigation_ready and padre.navigation_ready and cientista.navigation_ready)

	# policial
	var base = house.ponto_na_casa(Vector2(620, 975))
	var fantasma = load("res://scene/crianca.tscn").instantiate()
	house.y_sort.add_child(fantasma)
	fantasma.global_position = house.ponto_na_casa(base + Vector2(110, 0))
	policial.global_position = base
	policial.restante = 0.0
	# a criança passeia: com a espera zerada ela sairia andando na hora
	fantasma.espera_passeio = 0.0
	var parado_em = fantasma.global_position
	await esperar(8.0, func(): return fantasma.preso())
	checar(fantasma.preso() and fantasma.congelado(), "o policial prende o fantasma")
	checar(policial.global_position.distance_to(fantasma.global_position) <= policial.alcance + 2.0, "chegando perto (%.0f px)" % policial.global_position.distance_to(fantasma.global_position))
	checar(fantasma.global_position.distance_to(parado_em) < 3.0, "e o fantasma espera parado")
	checar(policial.restante > policial.recarga - 5.0, "e a recarga dele começa (%.0f s)" % policial.restante)
	var marcas = house.efeitos_chao.get_children().filter(func(n): return n.get_script() == load("res://scripts/marca_atracao.gd"))
	checar(marcas.size() == 1 and marcas[0].cor != marcas[0].COR, "a corrente do ímã aparece, em outra cor")
	var acao = fantasma.acoes[0]
	fantasma.executar(acao)
	checar(fantasma.recarga_restante.get(acao, 0.0) == 0.0, "preso não usa ação")
	await esperar(19.0, func(): return not fantasma.preso())
	checar(fantasma.preso(), "ainda preso aos 19 s")
	await esperar(3.0, func(): return not fantasma.preso())
	checar(not fantasma.preso() and not fantasma.congelado(), "solto depois de 20 s")

	# cientista
	policial.restante = 999.0
	cientista.global_position = base
	cientista.restante = 0.0
	var ref = weakref(fantasma)
	await esperar(8.0, func(): return ref.get_ref() == null)
	checar(ref.get_ref() == null, "o cientista suga o fantasma")
	checar(cientista.restante > cientista.recarga - 5.0 and not cientista.usando, "e volta a andar com a recarga dele (%.0f s)" % cientista.restante)

	# padre: um com bastante medo do lado, outro no círculo, outro longe
	var centro = house.ponto_na_casa(Vector2(1219, 953))
	padre.global_position = centro
	var perto = npcs[1]
	var vizinho = npcs[2]
	var longe = npcs[3]
	var lugares = [centro + Vector2(40, 0), centro + Vector2(-60, 40), centro + Vector2(0, -420)]
	var barras = [60.0, 30.0, 50.0]
	for i in 3:
		var npc = [perto, vizinho, longe][i]
		npc.global_position = house.ponto_na_casa(lugares[i])
		npc.atordoar(30.0)
		npc.sanidade = 0.0
		npc.barra_susto = barras[i]
	checar(longe.global_position.distance_to(centro) > padre.raio_reza, "o de longe está fora do círculo")
	padre.restante = 0.0
	await esperar(6.0, func(): return padre.restante > 0.0)
	checar(is_equal_approx(perto.barra_susto, 35.0) and is_equal_approx(vizinho.barra_susto, 5.0), "a reza tira 25 de quem está no círculo (%.1f, %.1f)" % [perto.barra_susto, vizinho.barra_susto])
	checar(is_equal_approx(longe.barra_susto, 50.0) and perto.nivel_medo == 1, "longe não muda e o nível não desce")

	# padre indo até alguém que está andando: a pessoa para e espera
	var andando = npcs[4]
	andando.global_position = house.ponto_na_casa(centro + Vector2(-300, 0))
	andando.sanidade = 0.0
	andando.barra_susto = 80.0
	andando.agent.target_position = house.ponto_na_casa(centro + Vector2(-300, -400))
	andando.tempo_atividade = 10.0
	await physics_frame
	padre.restante = 0.0
	# ela vinha andando: espera terminar de frear
	await esperar(0.5, func(): return false)
	var esperou_em = andando.global_position
	await esperar(10.0, func(): return padre.restante > 0.0)
	checar(is_equal_approx(andando.barra_susto, 55.0), "o padre vai até quem está andando e reza (%.1f)" % andando.barra_susto)
	checar(andando.global_position.distance_to(esperou_em) < 10.0, "e a pessoa espera parada (%.0f px)" % andando.global_position.distance_to(esperou_em))

	print("TUDO OK" if falhas == 0 else "%d FALHAS" % falhas)
	house.queue_free()
	await process_frame
	quit(1 if falhas > 0 else 0)
