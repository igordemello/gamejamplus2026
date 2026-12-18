extends SceneTree

func _initialize() -> void:
	call_deferred("verificar")

func verificar() -> void:
	await process_frame
	var house = load("res://scene/fases/casa/casa.tscn").instantiate()
	root.add_child(house)
	await process_frame
	var tutorial = house.get_node("tutorial")
	var vasos = get_nodes_in_group("levitavel")
	var vaso = tutorial.passos[1].alvo.call()
	var certo = vaso in vasos and tutorial.passos[1].alvo.call() == vaso
	vaso.ser_pego()
	var alternativo = tutorial.passos[1].alvo.call()
	certo = certo and alternativo != vaso and alternativo in get_nodes_in_group("levitavel")
	for outro in get_nodes_in_group("levitavel"):
		outro.ser_pego()
	certo = certo and tutorial.passos[1].alvo.call() == null
	vaso.reaparecer()
	certo = certo and tutorial.passos[1].alvo.call() == vaso
	if certo:
		print("OK: tutorial mantém o vaso, escolhe outro se ficar indisponível e oculta a seta quando não há vasos.")
	else:
		push_error("Alvo incorreto no tutorial")
	house.queue_free()
	await process_frame
	quit(0 if certo else 1)
