extends SceneTree

# Fase 2 (hospital): as camadas do Aseprite no level, paredes, cômodos, malhas, pontos e a festa andando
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
	var house = load("res://scene/fases/hospital/hospital.tscn").instantiate()
	root.add_child(house)
	await esperar(10)
	house.tutorial.terminar()
	var level = house.get_node("level")
	var mapa = house.get_world_2d().navigation_map

	# 1) cada camada do Aseprite é um Sprite2D com a base no pixel mais de baixo, no grupo certo
	# (a esticada à mão, como o asfalto, fica onde foi posta)
	var Fase = load("res://addons/fase_aseprite/fase_aseprite.gd")
	var camadas = Fase.dados("res://assets/aseprite/Hospital.aseprite").camadas
	var no_base = func(c):
		var no = level.get_node(Fase.pai_de(c)).find_child(c.nome, true, false)
		return no is Sprite2D and no.texture and no.texture.get_height() == c.h and (no.scale != Vector2.ONE or no.position.y == c.y + c.h)
	var certas = camadas.filter(no_base)
	checar(camadas.size() > 30 and certas.size() == camadas.size(), "as %d camadas viraram sprites com a base no lugar" % camadas.size())
	checar(level.get_node("ysort/paredes").get_children().all(func(n): return n.is_in_group("parede")), "paredes do ysort no grupo parede")
	checar(level.get_node("ysort/moveis").get_children().all(func(n): return n.is_in_group("movel")), "móveis no grupo movel")
	checar(house.chao == level.get_node("fundo/chao"), "a casa usa o chão do Aseprite")

	# 2) montar de novo não muda nada (o plugin roda toda vez que o .aseprite muda)
	var antes = level.find_children("*", "", true, false).size()
	Fase.atualizar(level, "res://assets/aseprite/Hospital.aseprite")
	await process_frame
	checar(level.find_children("*", "", true, false).size() == antes and camadas.all(no_base), "atualizar de novo não cria nem mexe em nada")

	# 3) paredes e lado de fora
	checar(house.eh_parede(Vector2(264, 300)) and house.eh_parede(Vector2(1365, 700)) and house.eh_parede(Vector2(699, 540)), "linhas pretas e paredes são parede")
	checar(not house.eh_parede(Vector2(1114, 760)) and not house.eh_parede(Vector2(1199, 400)), "chão do corredor e do banheiro não é parede")
	checar(house.fora_de_casa(Vector2(399, 1300)) and not house.fora_de_casa(Vector2(1114, 760)), "o estacionamento é lado de fora")

	# 4) cômodos: o meio de cada um é dele, todo chão é de algum (de parede a parede), e cada um tem um interruptor
	var centros = {"refeitorio": Vector2(899, 400), "banheiro": Vector2(1199, 400), "ressonancia": Vector2(1449, 400), "quarto": Vector2(739, 760), "quarto2": Vector2(1899, 860), "corredor": Vector2(1114, 760), "corredor2": Vector2(1544, 760), "recepcao": Vector2(1199, 1225)}
	checar(house.regionsHouse.size() == centros.size() and centros.keys().all(func(c): return house.comodo_em(centros[c]) == c), "os 8 cômodos estão no lugar")
	var sem_comodo = []
	for x in range(279, 2039, 8):
		for y in range(180, 1294, 8):
			if not house.eh_parede(Vector2(x, y)) and house.comodo_em(Vector2(x, y)) == "":
				sem_comodo.append(Vector2(x, y))
	checar(sem_comodo.is_empty(), "todo chão é de algum cômodo (fora a saída da porta) %s" % str(sem_comodo.slice(0, 5)))
	var interruptores = get_nodes_in_group("interruptor")
	checar(house.regionsHouse.all(func(r): return interruptores.filter(func(i): return i.comodo == r).size() == 1), "um interruptor por cômodo")
	checar(house.comodo_em(level.get_node("ysort/vasos/vaso_quarto").position).begins_with("quarto"), "o vaso do tutorial está no quarto")

	# 5) tudo que precisa de chão está na malha, e dá pra sair de todo lugar até o ponto de fuga
	var pontos = get_nodes_in_group("ponto_festa") + get_nodes_in_group("armadura") + get_nodes_in_group("caveira") + get_nodes_in_group("npc") + [house.ponto_fuga]
	var fora = pontos.filter(func(p): return house.ponto_na_casa(p.global_position).distance_to(p.global_position) > 3.0)
	checar(fora.is_empty(), "pontos da festa, armaduras, da caveira, convidados e fuga na malha %s" % str(fora.map(func(p): return p.name)))
	var sem_saida = pontos.filter(func(p):
		var caminho = NavigationServer2D.map_get_path(mapa, p.global_position, house.ponto_fuga.global_position, true, 1)
		return caminho.is_empty() or caminho[-1].distance_to(house.ponto_fuga.global_position) > 5.0)
	checar(sem_saida.is_empty(), "de todo ponto dá pra chegar no ponto de fuga %s" % str(sem_saida.map(func(p): return p.name)))
	# o zumbi (camadas 1 e 2) vem do estacionamento e entra pela porta
	var de_fora = NavigationServer2D.map_get_path(mapa, Vector2(399, 1300), Vector2(1114, 760), true, 3)
	checar(not de_fora.is_empty() and de_fora[-1].distance_to(Vector2(1114, 760)) < 5.0, "de fora dá pra entrar pela porta da frente")

	# 6) a festa anda: depois de um minuto todo mundo saiu do lugar e continua na malha
	var inicio = {}
	for npc in get_nodes_in_group("npc"):
		inicio[npc] = npc.global_position
	await esperar(60 * 60)
	var npcs = get_nodes_in_group("npc")
	checar(npcs.size() == 14, "os 14 convidados continuam na festa")
	checar(npcs.all(func(n): return n.global_position.distance_to(inicio[n]) > 20.0), "todo mundo andou")
	checar(npcs.all(func(n): return house.ponto_na_casa(n.global_position).distance_to(n.global_position) < 3.0), "ninguém saiu da malha")

	print("FALHAS: %d" % falhas)
	quit(falhas)
