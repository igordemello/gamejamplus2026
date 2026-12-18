extends SceneTree

var falhas = 0
var casa

func checar(ok: bool, texto: String) -> void:
	print(("OK " if ok else "FALHA ") + texto)
	if not ok:
		falhas += 1

func esperar(quadros: int) -> void:
	for i in quadros:
		await process_frame

func colocar(cena: String, onde: Vector2):
	var f = load("res://scene/" + cena + ".tscn").instantiate()
	f.position = casa.y_sort.to_local(onde)
	f.passeia = false
	casa.y_sort.add_child(f)
	await esperar(2)
	return f

func _initialize() -> void:
	call_deferred("rodar")

func rodar() -> void:
	await process_frame
	var gm = root.get_node("GameManager")
	gm.endless = false
	gm.sem_inimigos = true
	casa = load("res://scene/fases/casa/casa.tscn").instantiate()
	casa.tem_tutorial = false
	root.add_child(casa)
	await esperar(12)
	var palhaco = await colocar("palhaco", casa.ponto_na_casa(Vector2(330, 340)))
	var outro = await colocar("diabrete", casa.ponto_na_casa(Vector2(420, 340)))
	var alvo = await colocar("caveira", casa.get_node("level/pontos_caveira/caveira_cozinha").global_position)
	var acao = palhaco.acoes[2]
	var area = casa.ui.get_node("area_jogo")
	checar(acao.nome == "Contar uma piada" and acao.mira and acao.preco == 1 and acao.recarga == 45.0 and acao.icone.resource_path.contains("contar_piada"), "acao com mira, icone, preco e recarga")
	checar(acao.texto_medo(palhaco) == "x1.5", "a carta mostra o multiplicador")
	palhaco.executar(acao)
	checar(area.mira_fantasma == null, "acao trancada nao abre a mira")
	casa.liberadas[palhaco.chave_de(palhaco.scene_file_path, acao)] = true
	palhaco.executar(acao)
	checar(area.mira_fantasma == palhaco, "acao liberada abre a mira")
	checar(not palhaco.mira_valida(acao, palhaco.centro_desenho()) and not palhaco.mira_valida(acao, Vector2(-5000, -5000)), "mira recusa si proprio e chao vazio")
	checar(palhaco.mira_valida(acao, alvo.centro_desenho()) and palhaco.alvo_da_piada(alvo.centro_desenho()) == alvo, "mira seleciona a caveira em outro comodo")
	var npc = get_nodes_in_group("npc")[0]
	npc.set_physics_process(false)
	npc.zerar_medo()
	npc.tomar_susto("teste", 10, alvo)
	var medo_sem = npc.barra_susto
	var sanidade_sem = npc.sanidade
	var origem = palhaco.global_position
	# coloca o alvo sob o cursor real e usa a confirmação normal da mira.
	casa.camera.set_process(false)
	casa.camera.position += alvo.centro_desenho() - casa.get_global_mouse_position()
	casa.camera.force_update_scroll()
	await esperar(2)
	area.confirmar_mira()
	gm.tempo_normal()
	checar(palhaco.alvo_piada == alvo and palhaco.indo_contar_piada and alvo.multiplicador_susto == 1.0, "clique escolhe o alvo e inicia aproximacao sem aplicar de longe")
	for i in 1800:
		await process_frame
		if not palhaco.indo_contar_piada:
			break
	checar(palhaco.global_position.distance_to(origem) > 100.0, "palhaco viajou pela casa")
	checar(not palhaco.indo_contar_piada and alvo.multiplicador_susto == 1.5 and outro.multiplicador_susto == 1.0 and palhaco.multiplicador_susto == 1.0, "so o fantasma escolhido recebe o buff")
	checar(alvo.tempo_buff_piada > 39.0 and alvo.rotulo_buff_piada != null and alvo.rotulo_buff_piada.text == "x1.5 - 40s" and alvo.rotulo_buff_piada.visible, "indicador aparece com 40 segundos")
	checar(palhaco.recarga_restante.get(acao, 0.0) > 44.0, "recarga comeca ao entregar a piada")
	npc.zerar_medo()
	npc.tomar_susto("teste", 10, alvo)
	checar(is_equal_approx(npc.barra_susto, medo_sem * 1.5) and is_equal_approx(npc.sanidade, sanidade_sem), "medo aumenta exatamente 50%, sanidade conserva o dreno")
	await esperar(75)
	checar(alvo.tempo_buff_piada < 39.0 and alvo.rotulo_buff_piada.text != "x1.5 - 40s", "indicador conta os segundos")
	var antes = alvo.tempo_buff_piada
	paused = true
	await esperar(60)
	checar(is_equal_approx(alvo.tempo_buff_piada, antes), "pausa nao consome o buff")
	paused = false
	alvo.congelar(true)
	await esperar(60)
	checar(alvo.tempo_buff_piada < antes, "buff continua contando no fantasma preso")
	alvo.libertar()
	alvo.receber_buff_piada(1.5, 40.0)
	checar(alvo.multiplicador_susto == 1.5 and alvo.tempo_buff_piada == 40.0 and alvo.rotulo_buff_piada.text == "x1.5 - 40s", "renovar nao acumula multiplicadores")
	alvo.tween_buff_piada.custom_step(40.1)
	checar(alvo.multiplicador_susto == 1.0 and alvo.tempo_buff_piada == 0.0 and not alvo.rotulo_buff_piada.visible, "ao expirar o dano volta ao normal e o indicador some")
	npc.zerar_medo()
	npc.tomar_susto("teste", 10, alvo)
	checar(is_equal_approx(npc.barra_susto, medo_sem), "dano original restaurado")
	palhaco.recarga_restante[acao] = 0.0
	palhaco.executar_mira(acao, outro.centro_desenho())
	checar(palhaco.indo_contar_piada, "pode escolher outro alvo")
	outro.queue_free()
	await esperar(4)
	checar(not palhaco.indo_contar_piada and palhaco.recarga_restante.get(acao, 0.0) == 0.0, "alvo removido cancela e restitui a recarga")
	quit(falhas)
