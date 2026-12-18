extends SceneTree

const FESTA = "res://scene/fases/casa/casa.tscn"
const HOSPITAL = "res://scene/fases/hospital/hospital.tscn"

var falhas: Array = []

func checar(ok: bool, texto: String) -> void:
	print(("OK    " if ok else "FALHA ") + texto)
	if not ok:
		falhas.append(texto)

func _initialize() -> void:
	# o teste usa arquivos de verdade, inclusive os antigos para testar a migração
	if not str(ProjectSettings.get_setting("application/config/name")).begins_with("ResidentHaunter-Saves-QA"):
		push_error("Rode numa cópia com config/name começando por ResidentHaunter-Saves-QA.")
		quit(1)
		return
	await process_frame
	var gm = root.get_node("GameManager")
	if FileAccess.file_exists(gm.ARQUIVO_SAVES):
		DirAccess.remove_absolute(gm.ARQUIVO_SAVES)
	var progresso = ConfigFile.new()
	progresso.set_value("progresso", "fases_vencidas", [FESTA])
	progresso.save("user://progresso.cfg")
	var endless = ConfigFile.new()
	endless.set_value("endless", "recorde", 450)
	endless.save("user://endless.cfg")
	gm.carregar_saves()
	checar(gm.slot_ativo == 1 and gm.fases_vencidas == [FESTA] and gm.recorde_endless == 450, "importa a campanha e o Endless antigos para o slot 1")
	var saves_antigos = ConfigFile.new()
	saves_antigos.set_value("saves", "ativo", 1)
	saves_antigos.set_value("saves", "slots", {1: {"nome": "Slot 1", "fases_vencidas": [FESTA], "recorde": 450}})
	saves_antigos.save(gm.ARQUIVO_SAVES)
	gm.carregar_saves()
	checar(gm.fases_vencidas == [FESTA] and gm.recorde_endless == 450 and gm.ranks_campanha.is_empty() and gm.recordes_endless.is_empty(), "carrega o formato anterior dos slots sem perder o progresso")

	gm.intro_hub = false
	var hub = load("res://scene/hub.tscn").instantiate()
	root.add_child(hub)
	current_scene = hub
	await process_frame
	var pausa = hub.get_node("pausa")
	pausa.pausar()
	checar(pausa.get_node("%saves").visible and paused, "Saves aparece na pausa do hub")
	pausa.get_node("%saves").pressed.emit()
	var tela = pausa.get_node("%gerenciar_saves")
	checar(tela.visible and not pausa.botoes.visible, "abre o gerenciador sem despausar")
	var lista = tela.get_node("%lista")
	lista.get_child(1).pressed.emit()
	tela.get_node("%usar").pressed.emit()
	checar(gm.slot_ativo == 2 and gm.fases_vencidas.is_empty() and gm.recorde_endless == 0, "cria e ativa o slot 2 com progresso independente")
	gm.vencer_fase(HOSPITAL, "B")
	gm.vencer_fase(HOSPITAL, "A")
	gm.vencer_fase(HOSPITAL, "B")
	gm.salvar_recorde_endless(HOSPITAL, 900)
	gm.salvar_recorde_endless(HOSPITAL, 700)
	gm.salvar_recorde_endless(FESTA, 300)
	var esc = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	tela.get_node("%renomear").pressed.emit()
	tela.get_node("%nome").text = "Nome descartado"
	root.push_input(esc, true)
	await process_frame
	checar(not tela.get_node("%confirmacao").visible and gm.slots[2].nome == "Slot 2" and paused, "Esc cancela a renomeação")
	tela.get_node("%renomear").pressed.emit()
	tela.get_node("%nome").text = "Assombração"
	tela.get_node("%confirmar").pressed.emit()
	gm.carregar_saves()
	checar(gm.slot_ativo == 2 and gm.slots[2].nome == "Assombração" and gm.fases_vencidas == [HOSPITAL] and gm.recorde_endless == 900, "persiste slot ativo, nome, campanha e melhor recorde")
	checar(gm.ranks_campanha.get(HOSPITAL) == "A" and gm.recorde_da_fase(HOSPITAL) == 900 and gm.recorde_da_fase(FESTA) == 300, "persiste o melhor rank e o recorde de cada propriedade")

	lista.get_child(0).pressed.emit()
	tela.get_node("%usar").pressed.emit()
	checar(gm.slot_ativo == 1 and gm.fases_vencidas == [FESTA] and gm.recorde_endless == 450, "trocar de slot recupera os dados originais")
	checar(gm.ranks_campanha.is_empty() and gm.recorde_da_fase(FESTA) == 0 and gm.recorde_da_fase(HOSPITAL) == 0, "progresso antigo permanece concluído e o recorde geral não é atribuído a uma fase desconhecida")
	var selecao = hub.get_node("ui/selecao_fases")
	selecao.atualizar_travas()
	checar(not selecao.get_node("lista/fase_hospital").disabled, "a seleção de fases consulta o slot em uso")

	lista.get_child(1).pressed.emit()
	tela.get_node("%excluir").pressed.emit()
	checar(tela.get_node("%confirmacao").visible and gm.slots.has(2), "exclusão exige confirmação")
	root.push_input(esc, true)
	await process_frame
	checar(gm.slots.has(2) and not tela.get_node("%confirmacao").visible and paused, "Esc cancela a exclusão e mantém a pausa")
	tela.get_node("%excluir").pressed.emit()
	tela.get_node("%confirmar").pressed.emit()
	checar(not gm.slots.has(2) and gm.fases_vencidas == [FESTA], "exclui um slot inativo sem alterar o ativo")

	lista.get_child(2).pressed.emit()
	tela.get_node("%usar").pressed.emit()
	selecao.atualizar_travas()
	checar(selecao.get_node("lista/fase_hospital").disabled, "um slot novo volta a trancar as fases")
	tela.get_node("%excluir").pressed.emit()
	tela.get_node("%confirmar").pressed.emit()
	checar(gm.slot_ativo == 1 and not gm.slots.has(3), "excluir o ativo ativa outro slot existente")
	tela.get_node("%excluir").pressed.emit()
	tela.get_node("%confirmar").pressed.emit()
	gm.carregar_saves()
	checar(gm.slots.size() == 1 and gm.fases_vencidas.is_empty() and gm.recorde_endless == 0, "excluir o último slot reinicia o progresso sem reimportar os saves antigos")

	root.push_input(esc, true)
	await process_frame
	checar(not tela.visible and pausa.botoes.visible and paused, "Esc volta do gerenciador para a pausa")
	pausa.despausar()
	hub.queue_free()
	await process_frame

	var hospital = load(HOSPITAL).instantiate()
	root.add_child(hospital)
	current_scene = hospital
	await process_frame
	var pausa_fase = hospital.get_node("pausa")
	pausa_fase.pausar()
	checar(not pausa_fase.get_node("%saves").visible, "durante uma fase o gerenciador de saves fica indisponível")
	checar(not pausa_fase.get_node("%menu").visible, "antes de vencer a primeira fase a pausa não oferece voltar ao hub")
	pausa_fase.despausar()
	hospital.queue_free()
	await process_frame

	# fluxo real da campanha, da vitória da Festa até o novo diálogo no hub
	var festa = load(FESTA).instantiate()
	root.add_child(festa)
	current_scene = festa
	festa.tutorial.terminar()
	festa.objetivo_comodos = true
	var vitoria = await esvaziar_fase(festa)
	checar(gm.fases_vencidas == [FESTA] and gm.ranks_campanha.get(FESTA) == "B", "vitória da Festa grava o rank no slot ativo")
	checar(vitoria.get_node("%menu").visible and vitoria.get_node("%proxima_fase").visible, "primeira vitória oferece a volta ao hub e a próxima fase")
	vitoria.get_node("%menu").pressed.emit()
	await process_frame
	await process_frame
	checar(current_scene.scene_file_path == "res://scene/hub.tscn" and not current_scene.selecao.visible and current_scene.fantasmas().all(func(f): return f.prisao == null), "primeira vitória retorna ao hub com todos livres")
	current_scene.selecao.abrir()
	checar(not current_scene.selecao.get_node("lista/fase_hospital").disabled and current_scene.selecao.get_node("modos/endless").disabled, "no hub após a primeira vitória o Hospital está disponível e a Infinitude ainda trancada")
	current_scene.selecao.jogar(HOSPITAL)
	var limite = Time.get_ticks_msec() + 30000
	while (not is_instance_valid(current_scene) or current_scene.scene_file_path != HOSPITAL or root.has_node("carregando")) and Time.get_ticks_msec() < limite:
		await process_frame
	checar(is_instance_valid(current_scene) and current_scene.scene_file_path == HOSPITAL and not paused, "o Hospital carrega pela seleção do hub")
	if is_instance_valid(current_scene) and current_scene.scene_file_path == HOSPITAL:
		current_scene.get_node("pausa").pausar()
		checar(current_scene.get_node("pausa").get_node("%menu").visible, "após a primeira vitória também pode voltar ao hub pela pausa")
		current_scene.get_node("pausa").despausar()
		vitoria = await esvaziar_fase(current_scene)
		checar(not gm.campanha_concluida() and vitoria.get_node("%menu").visible and not vitoria.get_node("%proxima_fase").visible, "perder o Hospital oferece tentar de novo ou voltar ao hub")
		vitoria.get_node("%jogar_de_novo").pressed.emit()
		await process_frame
		await process_frame
		current_scene.objetivo_comodos = true
		current_scene.objetivo_policial = true
		vitoria = await esvaziar_fase(current_scene)
		checar(gm.campanha_concluida() and gm.ranks_campanha.get(HOSPITAL) == "A", "a segunda vitória conclui a campanha e salva o rank do Hospital")
		checar(vitoria.get_node("%menu").visible and vitoria.get_node("%menu").text == "Voltar ao hub", "segunda vitória libera o retorno ao hub")
		vitoria.get_node("%menu").pressed.emit()
		await process_frame
		await process_frame
		checar(current_scene.scene_file_path == "res://scene/hub.tscn" and current_scene.fantasmas().filter(func(f): return f.prisao != null).size() == 9 and not current_scene.selecao.visible, "retorno abre a sala pós-campanha com nove presos e a seleção fechada")
	print("%d falhas" % falhas.size())
	quit(1 if not falhas.is_empty() else 0)

func esvaziar_fase(fase):
	for npc in get_nodes_in_group("npc"):
		npc.queue_free()
	var vitoria = fase.get_node("vitoria")
	for i in 180:
		if vitoria.visible:
			break
		await process_frame
	if vitoria.animando:
		vitoria.tween_fim.custom_step(60.0)
	await process_frame
	return vitoria
