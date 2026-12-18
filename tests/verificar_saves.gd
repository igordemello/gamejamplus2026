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
	gm.vencer_fase(HOSPITAL)
	gm.salvar_recorde_endless(900)
	gm.salvar_recorde_endless(700)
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

	lista.get_child(0).pressed.emit()
	tela.get_node("%usar").pressed.emit()
	checar(gm.slot_ativo == 1 and gm.fases_vencidas == [FESTA] and gm.recorde_endless == 450, "trocar de slot recupera os dados originais")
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
	pausa_fase.despausar()
	print("%d falhas" % falhas.size())
	quit(1 if not falhas.is_empty() else 0)
