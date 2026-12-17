extends SceneTree

# mordida do morcego, berro da criança, cutucada do diabrete, levitação do cavaleiro e o palhaço repartido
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

	print("FALHAS: %d" % falhas)
	quit(falhas)
