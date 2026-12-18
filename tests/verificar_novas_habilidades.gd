extends SceneTree

# mordida do morcego, berro da criança, cutucada do diabrete, levitação do cavaleiro, palhaço, assassinada
# e a caveira (só a cabeçada liberada, alcances, volta mais lenta e o teleporte pelos pontos dos cômodos)
var falhas: int = 0
var house

func checar(certo: bool, texto: String) -> void:
	print(("ok   " if certo else "FALHA ") + texto)
	if not certo:
		falhas += 1

func esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame

func colocar(cena: String, onde: Vector2):
	var fantasma = load(cena).instantiate()
	fantasma.position = house.y_sort.to_local(onde)
	house.y_sort.add_child(fantasma)
	await esperar(2)
	# libera as ações trancadas
	for acao in fantasma.acoes:
		house.liberadas[fantasma.chave_de(fantasma.scene_file_path, acao)] = true
	return fantasma

func _initialize() -> void:
	await process_frame
	house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await esperar(10)
	var npcs = get_nodes_in_group("npc")
	var a = npcs[0]
	var b = npcs[1]
	var c = npcs[2]

	# ---------- morcego
	var morcego = await colocar("res://scene/morcego.tscn", a.global_position + Vector2(400, 0))
	var mordida = morcego.acoes[1]
	morcego.global_position = a.global_position + Vector2(600, 600)
	checar(not morcego.call(mordida.metodo), "mordida não sai sem ninguém colado")
	morcego.global_position = a.global_position + Vector2(30, -20)
	var sanidade = a.sanidade
	morcego.executar(mordida)
	checar(morcego.mordendo and morcego.vitima == a, "mordida gruda em quem está perto")
	await esperar(60)
	checar(morcego.global_position.distance_to(a.global_position) < 120.0, "o morcego vai junto da vítima")
	checar(a.tempo_stun > 0.0, "a vítima fica parada sendo sugada")
	await esperar(180)
	# cada gole tira 9 * 0,6 de sanidade, com ou sem repetição
	checar(absf((sanidade - a.sanidade) - 27.0) < 0.5, "os 5 goles somam 45 de medo (sanidade caiu %.1f)" % (sanidade - a.sanidade))
	checar(not morcego.is_in_group("fantasma"), "acabou: o morcego morre")
	await esperar(90)
	checar(not is_instance_valid(morcego), "e some")

	# ---------- criança
	var crianca = await colocar("res://scene/crianca.tscn", house.ponto_na_casa(a.global_position + Vector2(-500, 0)))
	var frames_crianca = crianca.sprite.sprite_frames
	checar(frames_crianca.get_frame_count("parada") == 5 and frames_crianca.get_frame_count("chorar") == 10 and crianca.sprite.is_playing(), "a Criança usa as folhas novas de idle e choro")
	checar(crianca.get_child(0).get_class() == "Node2D" and crianca.get_child(0).position == Vector2.ZERO and crianca.sprite.position.y < 0.0, "a Criança flutua com sombra no chão")
	var berro = crianca.acoes[1]
	checar(berro.mira and berro.em_grupo, "berro tem mira e conta grupo")
	crianca.executar(berro)
	var area_jogo = house.ui.get_node("area_jogo")
	checar(area_jogo.mira_fantasma == crianca and crianca.area_de(berro).has("direcao"), "mirando o berro, a área é um cone")
	area_jogo.terminar_mira()
	var san_a = a.sanidade
	var san_b = b.sanidade
	a.global_position = crianca.global_position + Vector2(150, 10)
	b.global_position = crianca.global_position + Vector2(-150, 0)
	crianca.executar_mira(berro, crianca.global_position + Vector2(100, 0))
	checar(crianca.sprite.flip_h, "a Criança vira para o lado do berro")
	checar(a.sanidade < san_a, "quem está no cone leva o berro")
	checar(b.sanidade == san_b, "quem está atrás não")
	checar(crianca.recarga_restante.get(berro, 0.0) > 0.0, "o berro gasta a recarga")

	# ---------- diabrete
	await esperar(30)
	var diabrete = await colocar("res://scene/diabrete.tscn", house.ponto_na_casa(c.global_position + Vector2(40, 0)))
	var cutucada = diabrete.acoes[1]
	var alvo = diabrete.npc_mais_perto()
	san_a = alvo.sanidade
	diabrete.executar(cutucada)
	checar(diabrete.cutucado == alvo and diabrete.ocupado(), "a cutucada vai atrás do mais perto")
	checar(not diabrete.quebrar_objetos(), "cutucando não quebra objeto")
	var lado = diabrete.lado
	var correu = false
	for i in 300:
		await process_frame
		if alvo.sanidade < san_a:
			correu = alvo.direcao_correr == -lado or alvo.tempo_stun > 0.0
			break
	checar(alvo.sanidade < san_a, "cutucou")
	checar(correu, "e a pessoa corre pro lado contrário")
	await esperar(30)
	checar(not diabrete.ocupado() and diabrete.z_index == 0, "depois volta ao normal")

	# ---------- cavaleiro
	var ponto = get_nodes_in_group("armadura")[1]
	var cavaleiro = await colocar("res://scene/cavaleiro.tscn", ponto.global_position)
	var levitacao = cavaleiro.acoes[1]
	checar(levitacao.texto_medo(cavaleiro) == "20" and levitacao.em_grupo, "a carta mostra o medo 20, em grupo")
	var perto = cavaleiro.global_position + Vector2(150, 0)
	var longe = cavaleiro.global_position + Vector2(400, 0)
	checar(house.intensidade_susto(perto) == 1.0, "sem levitação o susto vale 1")
	for npc in get_nodes_in_group("npc"):
		npc.atordoar(5.0)
	a.global_position = cavaleiro.global_position + Vector2(100, 0)
	b.global_position = cavaleiro.global_position + Vector2(500, 0)
	san_a = a.sanidade
	san_b = b.sanidade
	cavaleiro.executar(levitacao)
	checar(cavaleiro.levitando() and cavaleiro.sprite.animation == &"base", "as peças aparecem e a estátua vira só a base")
	checar(house.intensidade_susto(perto) == 1.0 and a.sanidade == san_a, "tremendo no chão ainda não assusta nem dobra")
	await esperar(50)
	checar(a.sanidade < san_a and b.sanidade == san_b, "as peças sobem e assustam só quem está no raio")
	checar(house.intensidade_susto(perto) == 2.0 and house.intensidade_susto(longe) == 1.0, "depois dentro do raio o susto vale 2, fora 1")
	await esperar(70)
	var elmo = cavaleiro.get_node("AnimatedSprite2D/elmo")
	checar(elmo.position.y < cavaleiro.lugar_peca[4].y - 6, "o elmo sobe flutuando")
	b.global_position = cavaleiro.global_position + Vector2(60, 0)
	checar(cavaleiro.call(cavaleiro.acoes[0].metodo) and cavaleiro.sprite.animation == &"base", "a espada ataca solta, sem a animação da estátua")
	checar(cavaleiro.chacoalho > 0.9 and b.sprite.modulate.g > 1.5, "susto dobrado: a armadura chacoalha e a pessoa pisca verde")
	cavaleiro.tempo_levitacao = 0.05
	await esperar(60)
	checar(not cavaleiro.levitando() and cavaleiro.sprite.animation == &"parada", "acabou: as peças voltam pro lugar")
	checar(house.intensidade_susto(perto) == 1.0, "e o susto volta a valer 1")

	# ---------- palhaço: se repartir ao meio
	var quarto = house.get_node("level/comodos/quarto")
	var contorno = quarto.navigation_polygon.get_outline(0)
	var soma = Vector2.ZERO
	for p in contorno:
		soma += p
	var meio = house.ponto_na_casa(quarto.to_global(soma / contorno.size()))
	for npc in get_nodes_in_group("npc"):
		npc.atordoar(20.0)
		npc.global_position = house.ponto_na_casa(meio + Vector2(0, 900))
	var palhaco = await colocar("res://scene/palhaco.tscn", meio)
	var repartir = palhaco.acoes[2]
	checar(repartir.recarga == 45.0 and repartir.em_grupo and repartir.icone != null, "repartir: recarga 45, em grupo e com ícone")
	a.global_position = meio + Vector2(40, 10)
	b.global_position = house.ponto_na_casa(meio + Vector2(-110, 0))
	checar(house.comodo_em(b.global_position) == "quarto" and house.comodo_em(c.global_position) != "quarto", "(b no quarto, c fora)")
	san_a = a.sanidade
	san_b = b.sanidade
	var san_c = c.sanidade
	palhaco.executar(repartir)
	for i in 120:
		await process_frame
		if palhaco.tempo_engolindo > 0.0:
			break
	checar(palhaco.engolido == a and a.global_position.distance_to(palhaco.global_position) < 10.0, "o mais perto é puxado pra dentro")
	checar(b.sanidade < san_b and c.sanidade == san_c, "assusta o cômodo todo e só ele")
	checar(san_a - a.sanidade > san_b - b.sanidade, "o engolido leva mais susto")
	await esperar(240)
	checar(palhaco.engolido == a and a.tempo_stun > 0.0, "fica preso uns segundos")
	await esperar(150)
	checar(palhaco.engolido == null and not palhaco.repartido and palhaco.sprite.visible, "depois de 5 s cospe e fecha")
	checar(a.tempo_stun <= 0.0 and a.global_position.distance_to(palhaco.global_position) > 20.0, "e a pessoa sai solta")
	checar(palhaco.recarga_restante.get(repartir, 0.0) > 30.0, "a recarga é de 45 s")

	# ---------- assassinada: grito e enforcamento
	for npc in get_nodes_in_group("npc"):
		npc.atordoar(30.0)
		npc.global_position = house.ponto_na_casa(meio + Vector2(0, 900))
	var assassinada = await colocar("res://scene/assassinada.tscn", meio)
	assassinada.passeia = false
	var grito = assassinada.acoes[0]
	var enforcar = assassinada.acoes[1]
	var frames = assassinada.sprite.sprite_frames
	checar(assassinada.tier == 2 and assassinada.tipo == 1 and assassinada.comodo_spawn == "" and assassinada.mortes_para_liberar == 0, "Assassinada: Poltergeist tier 2 sem requisito")
	var gritos = range(frames.get_frame_count("grito")).map(func(i): return int(frames.get_frame_texture("grito", i).region.position.x / 64) + 1)
	var enforcamentos = range(frames.get_frame_count("enforcar")).map(func(i): return int(frames.get_frame_texture("enforcar", i).region.position.x / 64) + 1)
	checar(gritos == [1, 2, 3, 4, 5, 6, 7, 5, 6, 7, 5, 6, 7] and enforcamentos == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 13, 14, 15, 13, 14, 15, 13, 14, 15, 13, 14, 15, 13, 14, 15], "grito repete os quadros 5, 6, 7 três vezes e enforcamento repete 13, 14, 15 seis vezes")
	checar(not assassinada.gritar() and not assassinada.enforcar(), "sem residentes na área não começa")
	a.global_position = meio + Vector2(40, 10)
	b.global_position = house.ponto_na_casa(meio + Vector2(-110, 0))
	san_a = a.sanidade
	san_b = b.sanidade
	san_c = c.sanidade
	assassinada.executar(grito)
	await esperar(150)
	checar(a.sanidade < san_a and b.sanidade < san_b and c.sanidade == san_c and not assassinada.ocupado(), "Gritar assusta todos do cômodo e volta ao idle")
	a.fraqueza = 0
	a.nivel_medo = 4
	a.sanidade = 0.0
	a.barra_susto = 95.0
	a.global_position = house.ponto_na_casa(meio + Vector2(100, 10))
	b.global_position = house.ponto_na_casa(meio + Vector2(0, 900))
	var chao = a.global_position
	assassinada.executar(enforcar)
	await esperar(24)
	checar(a.global_position.distance_to(meio) < chao.distance_to(meio) and a.altura_suspensao < 1.0, "Enforcar puxa o residente para perto antes de levitar")
	await esperar(76)
	checar(assassinada.alvo == a and a.suspenso_por == assassinada and a.altura_suspensao > 20.0 and a.global_position.distance_to(meio) < 80.0 and house.ponto_na_casa(a.global_position).distance_to(a.global_position) < 2.0, "Enforcar levanta e imobiliza o residente perto da Assassinada")
	checar(a.escala_cabeca_suspensa > 1.3 and is_instance_valid(a.desenho_suspenso), "a cabeça do residente incha durante o enforcamento")
	checar(assassinada.y_sort_enabled and assassinada.sprite.global_position.y > a.global_position.y, "a Assassinada é desenhada na frente do residente suspenso")
	var quadro_agitado = a.sprite.frame
	await esperar(8)
	checar(a.sprite.is_playing() and a.sprite.speed_scale > 2.0 and a.sprite.frame != quadro_agitado, "o residente se debate e agita as pernas durante o enforcamento")
	await esperar(202)
	checar(a.current_estado == a.Estado.Infarta and a.suspenso_por == null and a.altura_suspensao == 0.0 and a.escala_cabeca_suspensa == 1.0 and a.desenho_suspenso == null and not assassinada.ocupado(), "Enforcar pode infartar um residente de outra fraqueza e solta a vítima com a cabeça normal")
	checar(not assassinada.y_sort_enabled and assassinada.sprite.offset.y == assassinada.offset_sprite_y and a.sprite.speed_scale == 1.0, "soltar a vítima restaura a ordem de desenho e o movimento normal")
	b.nivel_medo = 1
	b.barra_susto = 0.0
	b.sanidade = b.sanidade_maxima
	b.global_position = meio + Vector2(40, 10)
	assassinada.recarga_restante[enforcar] = 0.0
	assassinada.executar(enforcar)
	await esperar(100)
	var foi_enforcado = b.suspenso_por == assassinada and b.escala_cabeca_suspensa > 1.3
	await esperar(100)
	checar(foi_enforcado and b.is_in_group("npc") and b.suspenso_por == null and b.altura_suspensao == 0.0 and b.escala_cabeca_suspensa == 1.0 and b.desenho_suspenso == null and b.sprite.self_modulate.a == 1.0, "se sobrevive ao enforcamento, o residente volta ao normal")
	b.global_position = meio + Vector2(40, 10)
	assassinada.recarga_restante[enforcar] = 0.0
	assassinada.executar(enforcar)
	await esperar(100)
	var estava_suspenso = b.suspenso_por == assassinada and b.altura_suspensao > 0.0
	assassinada.congelar(true)
	checar(estava_suspenso and b.suspenso_por == null and b.altura_suspensao == 0.0 and b.escala_cabeca_suspensa == 1.0 and b.desenho_suspenso == null and not assassinada.ocupado() and not assassinada.y_sort_enabled, "se a Assassinada for presa, o residente volta ao chão com a cabeça normal")
	assassinada.libertar()
	assassinada.recarga_restante[enforcar] = 0.0
	assassinada.executar(enforcar)
	await esperar(100)
	estava_suspenso = b.suspenso_por == assassinada and b.altura_suspensao > 0.0
	assassinada.queue_free()
	await esperar(2)
	checar(estava_suspenso and b.suspenso_por == null and b.altura_suspensao == 0.0 and b.escala_cabeca_suspensa == 1.0 and b.desenho_suspenso == null, "ao remover a Assassinada, a vítima sai da suspensão com a cabeça normal")

<<<<<<< Updated upstream
	# ---------- criança: choro e retorno ao idle
	for npc in get_nodes_in_group("npc"):
		npc.atordoar(10.0)
		npc.global_position = house.ponto_na_casa(meio + Vector2(0, 900))
	crianca = await colocar("res://scene/crianca.tscn", meio)
	crianca.passeia = false
	checar(not crianca.chorar(), "Chorar precisa de um residente no cômodo")
	b.global_position = meio + Vector2(40, 10)
	san_b = b.sanidade
	crianca.executar(crianca.acoes[0])
	checar(crianca.sprite.animation == &"chorar" and crianca.ocupado() and b.sanidade < san_b, "Chorar toca a animação e assusta o residente")
	await esperar(45)
	checar(crianca.sprite.animation == &"chorar" and crianca.sprite.frame >= 3, "a animação de choro avança pelos quadros")
	await esperar(60)
	checar(crianca.sprite.animation == &"parada" and crianca.sprite.is_playing() and not crianca.ocupado(), "depois do choro volta ao idle")
	var respirou = false
	var flutuou = false
	for i in 120:
		await process_frame
		respirou = respirou or crianca.sprite.scale.y > crianca.escala_sprite.y
		flutuou = flutuou or crianca.sprite.position.y != crianca.altura_sprite
	checar(respirou and flutuou, "parada, a Criança respira e flutua")
	crianca.passeia = true
	crianca.destino_passeio = house.ponto_na_casa(meio + Vector2(-100, 0))
	var inclinou = false
	for i in 45:
		await process_frame
		inclinou = inclinou or absf(crianca.sprite.rotation) > 0.01
	checar(crianca.global_position.distance_to(meio) > 10.0 and inclinou and crianca.sprite.animation == &"parada" and not crianca.sprite.flip_h, "passeia levitando, inclina e vira o corpo")
=======
	# ---------- caveira
	var modelo_caveira = load("res://scene/caveira.tscn").instantiate()
	var liberadas_caveira = modelo_caveira.acoes.filter(func(x): return x.preco <= 0).map(func(x): return x.metodo)
	checar(liberadas_caveira == [&"cabecada"] and modelo_caveira.acoes.size() == 3, "caveira: só a cabeçada vem liberada %s" % [liberadas_caveira])
	checar(is_equal_approx(modelo_caveira.raio_risada, 242.0) and is_equal_approx(modelo_caveira.raio_mordida, 176.0) and is_equal_approx(modelo_caveira.velocidade_volta, modelo_caveira.velocidade * 0.8), "risada 242 e mordida 176 (+10%), volta da cabeçada 20% mais lenta")
	modelo_caveira.free()
	var comodos_com_ponto = get_nodes_in_group("caveira").map(func(p): return house.comodo_em(p.global_position))
	var todos_comodos = house.regionsHouse.map(func(r): return String(r.name))
	comodos_com_ponto.sort()
	todos_comodos.sort()
	checar(comodos_com_ponto == todos_comodos, "um ponto de teleporte da caveira em cada cômodo %s" % [comodos_com_ponto])
	var carta_caveira = house.ui.get_node("painel_fantasmas/lista/card_caveira")
	checar(carta_caveira.pontos_spawn == &"caveira" and get_nodes_in_group("caveira").all(func(p): return area_jogo.pode_soltar_em(carta_caveira, p.global_position)), "a carta da caveira cai em qualquer ponto dela, não só na lareira")
	checar(not area_jogo.pode_soltar_em(carta_caveira, house.ponto_fuga.global_position) and carta_caveira.requisito().contains("cada cômodo"), "fora dos pontos não cai, e o requisito explica")
	var lareira = house.get_node("level/pontos_caveira/caveira_sala")
	var caveira = await colocar("res://scene/caveira.tscn", lareira.global_position)
	lareira.ocupante = caveira
	var teleporte = caveira.acao_teleporte
	checar(teleporte != null and caveira.acoes[-1] == teleporte and teleporte.mira and is_equal_approx(teleporte.recarga, 45.0), "caveira ganha o Teleportar (com mira, recarga 45)")
	var destino = house.get_node("level/pontos_caveira/caveira_cozinha")
	checar(caveira.mira_valida(teleporte, destino.global_position + Vector2(20, 10)) and not caveira.mira_valida(teleporte, lareira.global_position) and not caveira.mira_valida(teleporte, house.ponto_fuga.global_position), "a mira só vale perto de um ponto livre")
	caveira.executar_mira(teleporte, destino.global_position + Vector2(20, 10))
	await esperar(30)
	checar(caveira.global_position.is_equal_approx(destino.global_position) and destino.ocupante == caveira and lareira.livre(), "teleportou pro ponto da cozinha e liberou o da sala")
	checar(caveira.recarga_restante.get(teleporte, 0.0) > 40.0, "gastou a recarga de 45 s")
	caveira.executar_mira(teleporte, lareira.global_position)
	await esperar(30)
	checar(caveira.global_position.is_equal_approx(destino.global_position), "em recarga não teleporta de novo")
	for npc in get_nodes_in_group("npc"):
		npc.atordoar(30.0)
	var alvo_cabecada = get_nodes_in_group("npc")[0]
	alvo_cabecada.global_position = house.ponto_na_casa(destino.global_position + Vector2(-110, 40))
	caveira.executar(caveira.acoes[2])
	var voltando = false
	for i in 600:
		await process_frame
		if caveira.voltando:
			voltando = true
			break
	checar(voltando and caveira.casa.is_equal_approx(destino.global_position), "a cabeçada volta pro ponto do teleporte")
	var antes_volta = caveira.global_position
	await esperar(10)
	var passo_volta = caveira.global_position.distance_to(antes_volta) / 10.0
	checar(passo_volta <= caveira.velocidade_volta / 60.0 + 0.5, "voltando anda a %.1f px por quadro (velocidade_volta)" % passo_volta)
	for i in 600:
		await process_frame
		if not caveira.voltando:
			break
	checar(not caveira.voltando and caveira.global_position.distance_to(destino.global_position) < 3.0, "chegou de volta no ponto")
>>>>>>> Stashed changes

	print("FALHAS: %d" % falhas)
	quit(falhas)
