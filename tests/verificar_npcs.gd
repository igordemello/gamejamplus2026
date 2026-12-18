extends SceneTree

var falhas: int = 0

func _initialize() -> void:
	call_deferred("verificar")

func exigir(condicao: bool, mensagem: String) -> void:
	if not condicao:
		push_error(mensagem)
		falhas += 1

# fraqueza de cada convidado e a tabela de eficácia do design (fraqueza -> eficaz, neutro, não eficaz)
const FRAQUEZAS = {
	"Policial": "Espectro", "Advogado": "Aparicao", "Gótica": "Aparicao", "Psicopata": "Poltergeist",
	"Adulto religioso": "Demonio", "Atleta": "Poltergeist", "Hippie": "Espectro", "Idoso": "Demonio",
	"Cientista": "Aparicao", "Criança": "Aparicao", "Padre": "Demonio",
	"Linguiça": "Espectro", "Estrategista": "Demonio",
}
const TABELA = {
	"Demonio": ["Poltergeist", "Aparicao", "Espectro"], "Poltergeist": ["Demonio", "Espectro", "Aparicao"],
	"Aparicao": ["Espectro", "Demonio", "Poltergeist"], "Espectro": ["Aparicao", "Poltergeist", "Demonio"],
}
const FANTASMAS = ["cavaleiro", "caveira", "geleia", "crianca", "diabrete", "palhaco", "cao", "zumbi", "morcego", "possuida", "assassinada"]

func verificar_fraqueza(npc) -> void:
	var tipos = load("res://scripts/fantasma.gd").Tipo
	var nome = npc.dados_lore().nome
	var ordem = [FRAQUEZAS[nome]] + TABELA[FRAQUEZAS[nome]]
	exigir(npc.tipos_por_categoria().map(func(t): return tipos.find_key(t)) == ordem, "Categorias erradas: " + nome)
	for cena in FANTASMAS:
		var fantasma = load("res://scene/%s.tscn" % cena).instantiate()
		var tipo = tipos.find_key(fantasma.tipo)
		exigir(npc.mata_do_coracao(fantasma) == (tipo == FRAQUEZAS[nome]), "Infarto errado: %s / %s" % [nome, cena])
		exigir(npc.categoria(fantasma.tipo) == ordem.find(tipo), "Categoria errada: %s / %s" % [nome, cena])
		fantasma.free()

# medo da ação vezes a categoria (sem sanidade): 40 de um fantasma não eficaz dá 20, da fraqueza dá 60
func verificar_medo(npc) -> void:
	var tipos = load("res://scripts/fantasma.gd").Tipo
	for cena in FANTASMAS:
		var fantasma = load("res://scene/%s.tscn" % cena).instantiate()
		# sem sanidade (o escudo some) e sem repetição: só a categoria muda o medo
		npc.nivel_medo = 1
		npc.barra_susto = 0.0
		npc.sanidade = 0.0
		npc.repeticoes.clear()
		npc.tomar_susto("teste", 40, fantasma)
		var esperado = 40.0 * [1.5, 1.25, 1.0, 0.5][npc.categoria(fantasma.tipo)]
		exigir(is_equal_approx(npc.barra_susto, esperado), "Medo errado: %s / %s (%.1f)" % [npc.dados_lore().nome, cena, npc.barra_susto])
		fantasma.free()
	npc.barra_susto = 0.0
	npc.sanidade = npc.sanidade_maxima

func verificar() -> void:
	await process_frame
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await process_frame
	var npcs = get_nodes_in_group("npc")
	exigir(npcs.size() == 10, "A casa precisa começar com 10 NPCs")
	exigir(get_nodes_in_group("inimigo").is_empty(), "Inimigo presente no início")
	var nomes = {}
	var modelo = load("res://scene/npc.tscn").instantiate()
	var escala_padrao = modelo.get_node("AnimatedSprite2D").scale
	modelo.free()
	for npc in npcs:
		exigir(npc.escala_sprite.is_equal_approx(escala_padrao), "Escala diferente do padrão: " + npc.dados_lore().nome)
		verificar_fraqueza(npc)
		var nome = npc.visual.get_meta("nome_tipo")
		exigir(not nomes.has(nome), "NPC repetido: " + nome)
		nomes[nome] = true
		exigir(npc.visual.get_frame_count("andar") == 6, "Animação incompleta: " + nome)
		for i in 6:
			var quadro = npc.visual.get_frame_texture("andar", i)
			exigir(quadro.region == Rect2(i * 32, 0, 32, 64), "Recorte incorreto: " + nome)
			var caminho = quadro.atlas.resource_path
			exigir(caminho.begins_with("res://assets/REFACTOR NPCs/") or caminho.begins_with("res://assets/fase2/NPCs/"), "Sprite antigo: " + nome)
	verificar_medo(npcs[0])
	for nome in ["Advogado", "Atleta", "Criança", "Gótica", "Hippie", "Idoso", "Psicopata", "Adulto religioso", "Linguiça", "Estrategista"]:
		exigir(nomes.has(nome), "NPC ausente: " + nome)
	var gm = root.get_node("GameManager")
	gm.mortes = house.mortes_para("policial") - 1
	house.registrar_morte(npcs[0])
	exigir(get_nodes_in_group("policial").is_empty(), "Polícia chegou antes do limite")
	gm.mortes = house.mortes_para("policial")
	house.registrar_morte(npcs[0])
	await process_frame
	var policiais = get_nodes_in_group("policial")
	exigir(policiais.size() == 1, "Polícia não chegou no limite de mortes")
	verificar_fraqueza(policiais[0])
	exigir(policiais[0].visual.resource_path == "res://assets/npc/policial.tres", "Visual errado do policial")
	exigir(policiais[0].visual.get_frame_count("andar") == 6, "Animação incompleta do policial")
	house.registrar_morte(npcs[0])
	exigir(get_nodes_in_group("policial").size() == 1, "Polícia duplicada")
	# padre e cientista chegam depois, cada um com a fraqueza dele
	for nome in ["padre", "cientista"]:
		gm.mortes = house.mortes_para(nome)
		house.registrar_morte(npcs[0])
	await process_frame
	var inimigos = get_nodes_in_group("inimigo")
	exigir(inimigos.size() == 3, "Padre e cientista não chegaram")
	for inimigo in inimigos:
		verificar_fraqueza(inimigo)
	if falhas == 0:
		print("OK: 10 NPCs únicos, sprites novos, fraquezas e eficácia dos tipos contra os 11 fantasmas, medo por categoria e policial, padre e cientista chegando com as mortes.")
	house.queue_free()
	await process_frame
	quit(1 if falhas > 0 else 0)
