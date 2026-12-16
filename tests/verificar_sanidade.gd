extends SceneTree

# sanidade, medo caindo, repetição, medo passivo e os níveis 1 a 5 (infarto no 4 -> 5 e na fuga)
# godot --headless --path . --fixed-fps 60 --script res://tests/verificar_sanidade.gd

var falhas: Array = []

func _initialize() -> void:
	call_deferred("rodar")

func checar(ok: bool, texto: String) -> void:
	print(("OK   " if ok else "FALHA ") + texto)
	if not ok:
		falhas.append(texto)

func esperar(n: int) -> void:
	for i in n:
		await process_frame

func perto(a: float, b: float) -> bool:
	return absf(a - b) < 0.01

# um npc limpo: nível, barra e sanidade escolhidos, sem repetição e parado (o atordoar segura ele no lugar)
func preparar(npc, nivel: int, barra: float, sanidade: float) -> void:
	npc.nivel_medo = nivel
	npc.barra_susto = barra
	npc.sanidade = sanidade
	npc.repeticoes.clear()
	npc.atordoar(30.0)

func rodar() -> void:
	await process_frame
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await esperar(30)
	house.tutorial.terminar()
	await esperar(2)
	var Npc = load("res://scripts/npc.gd")
	var Fantasma = load("res://scripts/fantasma.gd")
	var npcs = get_nodes_in_group("npc")
	checar(npcs.all(func(n): return n.nivel_medo == 1 and n.sanidade == n.sanidade_maxima), "todo mundo começa no nível 1 com a sanidade cheia")

	var fantasmas = ["morcego", "cavaleiro", "crianca", "diabrete", "geleia", "cao", "zumbi", "caveira", "palhaco"].map(
		func(c): return load("res://scene/%s.tscn" % c).instantiate())
	var a = npcs[0]
	var fraco = fantasmas.filter(func(f): return f.tipo == a.fraqueza)[0]
	var outro = fantasmas.filter(func(f): return f.tipo != a.fraqueza)[0]

	# escudo: com a sanidade cheia só metade do medo entra, e a sanidade cai pelo tier
	preparar(a, 1, 0.0, 100.0)
	var categoria = Npc.MEDO_CATEGORIA[a.categoria(outro.tipo)]
	a.tomar_susto("teste", 40, outro)
	checar(perto(a.barra_susto, 40.0 * categoria * 0.5), "sanidade cheia segura metade do medo (%.2f)" % a.barra_susto)
	var sanidade_depois = 100.0 - 40.0 * Fantasma.SANIDADE_POR_TIER[outro.tier]
	checar(perto(a.sanidade, sanidade_depois), "a sanidade cai %.0f%% do medo no tier %d" % [Fantasma.SANIDADE_POR_TIER[outro.tier] * 100.0, outro.tier])
	checar(Fantasma.SANIDADE_POR_TIER[1] > Fantasma.SANIDADE_POR_TIER[2] and Fantasma.SANIDADE_POR_TIER[2] > Fantasma.SANIDADE_POR_TIER[3], "tier baixo tira mais sanidade")

	# repetição: a mesma ação logo de novo rende metade; outra ação não perde nada
	var antes = a.barra_susto
	a.tomar_susto("teste", 40, outro)
	checar(perto(a.barra_susto - antes, 40.0 * categoria * (1.0 - 0.5 * sanidade_depois / 100.0) * 0.5), "a mesma ação de novo rende metade")
	preparar(a, 1, 0.0, 0.0)
	a.tomar_susto("um", 20, outro)
	a.tomar_susto("dois", 20, outro)
	checar(perto(a.barra_susto, 40.0 * categoria), "outra ação não sente a repetição")
	# esquecida com o tempo
	preparar(a, 1, 0.0, 0.0)
	a.tomar_susto("teste", 40, outro)
	a.tempo_jogo += a.tempo_esquecer * 2.0
	a.barra_susto = 0.0
	a.tomar_susto("teste", 40, outro)
	checar(perto(a.barra_susto, 40.0 * categoria), "a repetição é esquecida com o tempo")

	# o medo cai sozinho conforme a sanidade; sem sanidade, não cai
	var b = npcs[1]
	preparar(b, 1, 50.0, 100.0)
	await esperar(60)
	checar(b.barra_susto < 49.0 and b.barra_susto > 46.0, "com sanidade o medo cai (%.2f)" % b.barra_susto)
	preparar(b, 1, 50.0, 0.0)
	await esperar(60)
	checar(perto(b.barra_susto, 50.0), "sem sanidade o medo não cai (%.2f)" % b.barra_susto)

	# medo passivo: nível 3 passa medo pra quem está perto, nível 1 não
	var c = npcs[2]
	var d = npcs[3]
	preparar(c, 3, 0.0, 0.0)
	preparar(d, 1, 0.0, 0.0)
	for n in npcs:
		if n != c and n != d:
			n.global_position = Vector2(-5000, -5000)
			n.atordoar(30.0)
	d.global_position = c.global_position + Vector2(50, 0)
	await esperar(60)
	checar(d.barra_susto > 1.5 and d.barra_susto < 2.5, "assustado passa medo pra quem está perto (%.2f)" % d.barra_susto)
	checar(perto(c.barra_susto, 0.0), "quem está no nível 1 não passa medo")

	# sem fantasma ninguém foge: no nível 4 o objeto para em 99
	preparar(d, 4, 98.0, 100.0)
	d.tomar_susto("vaso", 50)
	checar(d.nivel_medo == 4 and d.barra_susto == 99.0, "objeto não faz ninguém fugir")

	# do 4 pro 5: outro tipo faz fugir, a fraqueza mata do coração
	preparar(c, 4, 99.0, 0.0)
	var outro_c = fantasmas.filter(func(f): return f.tipo != c.fraqueza)[0]
	c.tomar_susto("teste", 40, outro_c)
	checar(c.nivel_medo == 5 and c.current_estado == Npc.Estado.Foge, "do 4 pro 5 com outro tipo: foge")
	# fugindo: encher com outro tipo não mata, com a fraqueza mata
	c.tomar_susto("outra", 100, outro_c)
	checar(c.current_estado == Npc.Estado.Foge, "fugindo, encher com outro tipo não mata")
	c.tomar_susto("fraqueza", 100, fantasmas.filter(func(f): return f.tipo == c.fraqueza)[0])
	checar(c.current_estado == Npc.Estado.Infarta, "fugindo, encher com a fraqueza mata do coração")
	preparar(a, 4, 99.0, 0.0)
	a.tomar_susto("teste", 40, fraco)
	checar(a.current_estado == Npc.Estado.Infarta, "do 4 pro 5 com a fraqueza: infarta em vez de fugir")
	# a fraqueza antes do nível 4 só assusta
	preparar(d, 3, 99.0, 0.0)
	d.tomar_susto("teste", 40, fantasmas.filter(func(f): return f.tipo == d.fraqueza)[0])
	checar(d.nivel_medo == 4 and d.current_estado == Npc.Estado.Insano, "no 3 a fraqueza só sobe pro 4 (insano)")

	for f in fantasmas:
		f.free()
	print("FALHAS: ", falhas.size())
	quit(1 if falhas.size() > 0 else 0)
