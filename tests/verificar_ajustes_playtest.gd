extends SceneTree

var falhas: int = 0
var house

func checar(certo: bool, texto: String) -> void:
	print(("OK   " if certo else "FALHA ") + texto)
	if not certo:
		falhas += 1

func esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame

func _initialize() -> void:
	await process_frame
	house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await esperar(10)
	var tutorial = house.tutorial
	var gm = root.get_node("GameManager")
	checar(tutorial.rodando() and tutorial.bloqueia_mapa(), "guia inicial bloqueia cliques no cenário")
	tutorial.pedir_saida()
	checar(tutorial.rodando(), "o primeiro clique para sair pede confirmação")
	tutorial.avancar()
	await esperar(10)
	checar(tutorial.proximo.disabled and tutorial.alvo != null, "exercício do vaso exige uma ação e mostra o alvo")
	checar(tutorial.painel.size.y < 300.0, "painel do exercício deixa o cenário visível")

	var vaso = tutorial.alvo
	var npcs = get_nodes_in_group("npc")
	var pessoa = npcs.filter(func(n): return vaso.na_area(n.global_position)).front()
	vaso.levantar()
	for i in 12:
		vaso.aplicar_susto()
		if gm.total_sustos > 0:
			break
	await esperar(5)
	checar(tutorial.concluido and tutorial.atual == 1, "levitar até ganhar uma moeda conclui o exercício e espera soltar")
	vaso.soltar()
	await esperar(100)
	checar(tutorial.atual == 2 and tutorial.proximo.disabled, "soltar o vaso leva ao exercício da invocação")

	var base = house.ponto_na_casa(Vector2(620, 975))
	var morcego = load("res://scene/morcego.tscn").instantiate()
	house.y_sort.add_child(morcego)
	morcego.global_position = base
	morcego.set_physics_process(false)
	await esperar(100)
	checar(tutorial.atual == 3 and tutorial.proximo.disabled, "invocar leva ao exercício da habilidade")
	var voo = morcego.acoes.filter(func(a): return a.metodo == &"direcionar_voo").front()
	var area_jogo = house.ui.get_node("area_jogo")
	checar(voo.mira and voo.recarga == 30.0 and voo.preco == 0 and voo.icone != null, "direcionar voo tem mira, ícone e recarga de 30 segundos")
	morcego.executar(voo)
	checar(area_jogo.mira_fantasma == morcego and voo.vetor_mira, "a mira mostra o vetor do voo")
	checar(not morcego.mira_valida(voo, base), "mira sem direção é inválida")
	area_jogo.terminar_mira()
	var posicao = morcego.global_position
	var vetor = Vector2(120, -80)
	morcego.executar_mira(voo, posicao + vetor)
	checar(morcego.direcao.is_equal_approx(vetor.normalized()) and morcego.global_position == posicao, "redireciona o voo sem teletransportar")
	checar(morcego.recarga_restante[voo] == 30.0, "confirmar a direção inicia a recarga")
	morcego.executar_mira(voo, posicao - Vector2(100, 0))
	checar(morcego.direcao.is_equal_approx(vetor.normalized()), "a recarga impede redirecionar de novo")
	morcego._physics_process(1.0 / 60.0)
	checar((morcego.global_position - posicao).distance_to(vetor.normalized() * morcego.velocidade / 60.0) < 0.05, "morcego voa na direção escolhida")
	await esperar(5)
	checar(not tutorial.concluido, "redirecionar sem assustar não conclui o exercício de medo")
	pessoa.global_position = house.ponto_na_casa(base + Vector2(25, 0))
	pessoa.atordoar(5.0)
	morcego.executar(morcego.acoes[0])
	await esperar(100)
	checar(tutorial.atual == 4 and tutorial.proximo.disabled, "assustar alguém com uma habilidade conclui o exercício")
	var lore = house.get_node("lore")
	lore.abrir(tutorial.marcado_vivo())
	await esperar(5)
	checar(not tutorial.painel.visible, "o guia deixa a ficha do convidado visível")
	lore.fechar()
	await esperar(100)
	checar(tutorial.atual == 5 and not tutorial.proximo.disabled, "consultar a ficha libera as explicações")
	tutorial.proximo.pressed.emit()
	tutorial.proximo.pressed.emit()
	checar(tutorial.atual == 7 and house.ui.objetivos_abertos, "passo dos objetivos abre o painel de objetivos")
	tutorial.proximo.pressed.emit()
	tutorial.proximo.pressed.emit()
	checar(tutorial.atual == 9 and tutorial.proximo.disabled, "guia pede para praticar a câmera")
	house.camera.zoom_alvo += 0.2
	await esperar(100)
	checar(tutorial.atual == 10 and not tutorial.proximo.disabled, "mexer na câmera leva ao encerramento do guia")
	var nivel = pessoa.nivel_medo
	tutorial.proximo.pressed.emit()
	checar(pessoa.nivel_medo == nivel and nivel > 1, "o fim do tutorial preserva o progresso da partida")
	await esperar(10)
	checar(not tutorial.rodando() and house.tempo_partida > 0.0, "o relógio começa a contar após o guia")
	tutorial.comecar(house)
	tutorial.avancar()
	checar(not tutorial.proximo.disabled, "a revisão pela pausa permite navegar pelas instruções")
	tutorial.terminar()

	# Alvos imóveis para controlar a ordem de encontro durante a perseguição.
	for npc in npcs:
		npc.set_physics_process(false)
		npc.set_process(false)
		npc.global_position = house.ponto_na_casa(Vector2(1450, 840))
	var primeiro = npcs[0]
	var interceptador = npcs[1]
	var zumbi = load("res://scene/zumbi.tscn").instantiate()
	house.y_sort.add_child(zumbi)
	zumbi.global_position = base
	primeiro.global_position = house.ponto_na_casa(base + Vector2(100, 0))
	interceptador.global_position = house.ponto_na_casa(base + Vector2(-120, 0))
	await esperar(5)
	var arranhao = zumbi.acoes.filter(func(a): return a.metodo == &"arranhao").front()
	zumbi.executar(arranhao)
	checar(zumbi.alvo == primeiro and zumbi.perseguindo, "arranhão começa seguindo o NPC mais perto pelo caminho")
	await esperar(10)
	var direcao = zumbi.global_position.direction_to(primeiro.global_position)
	interceptador.global_position = zumbi.global_position + direcao * 18.0
	var sanidade_primeiro = primeiro.sanidade
	var sanidade_interceptador = interceptador.sanidade
	await esperar(60)
	checar(interceptador.sanidade < sanidade_interceptador and primeiro.sanidade == sanidade_primeiro, "arranhão atinge a primeira pessoa interceptada durante a perseguição")
	checar(zumbi.recarga_restante.get(arranhao, 0.0) > 0.0, "recarga do arranhão começa no golpe")
	zumbi.queue_free()
	await esperar(2)
	# Se o destino desaparece durante a caminhada, a perseguição continua com o próximo mais perto.
	zumbi = load("res://scene/zumbi.tscn").instantiate()
	house.y_sort.add_child(zumbi)
	zumbi.global_position = base
	primeiro.global_position = house.ponto_na_casa(base + Vector2(100, 0))
	interceptador.global_position = house.ponto_na_casa(base + Vector2(-120, 0))
	await esperar(5)
	arranhao = zumbi.acoes.filter(func(a): return a.metodo == &"arranhao").front()
	zumbi.executar(arranhao)
	primeiro.remove_from_group("npc")
	await esperar(5)
	checar(zumbi.perseguindo and zumbi.alvo == interceptador, "perseguição troca de alvo quando o primeiro sai da festa")
	primeiro.add_to_group("npc")

	var fogo = house.get_node("level/ysort/moveis/lareira/fogo_lareira")
	var ponto_caveira = house.get_node("level/pontos_caveira/caveira_sala")
	checar(fogo.global_position.is_equal_approx(Vector2(881, 94)) and fogo.get_parent().global_position.y < ponto_caveira.global_position.y, "o fogo mantém a posição e ordena atrás da caveira")
	print("FALHAS: %d" % falhas)
	house.queue_free()
	await process_frame
	quit(falhas)
