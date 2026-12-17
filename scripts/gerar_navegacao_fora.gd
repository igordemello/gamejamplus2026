extends SceneTree

# Gera a malha de navegação do lado de fora da casa (o .tres do level/navegacao/malha_fora, a grama),
# usada pelo zumbi pra contornar a casa e entrar pela porta da frente.
# Não dá pra fazer pelo botão Bake do editor (o cenário são sprites, não tem colisão).
# Rode de novo se mudar o formato da casa (sem a fase no fim, é a casa):
#   godot --headless --path . --script res://scripts/gerar_navegacao_fora.gd -- res://scene/fases/hospital/hospital.tscn
# Metadata do nó navegacao do level: area_fora (um pouco além do que a câmera mostra, pra caber o caminho
# até a porta) e corredor_fora (o pedaço do corredor de fuga que fica do lado de fora: já é da malha
# da casa, não pode sobrepor; os links porta_esquerda/porta_direita ligam as duas malhas pelos lados dele).

const PASSO = 4
var AREA: Rect2i
var CORREDOR: Rect2

func _initialize() -> void:
	_gerar()

func _gerar() -> void:
	await process_frame
	var cena = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://scene/fases/casa/casa.tscn"
	var house = load(cena).instantiate()
	root.add_child(house)
	await process_frame
	AREA = house.get_node("level/navegacao").get_meta("area_fora")
	CORREDOR = house.get_node("level/navegacao").get_meta("corredor_fora")

	# casa = tudo que não é lado de fora; vira obstáculo
	var tamanho = AREA.size / PASSO
	var casa = BitMap.new()
	casa.create(tamanho)
	for y in tamanho.y:
		for x in tamanho.x:
			var pos = Vector2(AREA.position + Vector2i(x, y) * PASSO) + Vector2.ONE * PASSO / 2.0
			casa.set_bit(x, y, not house.fora_de_casa(pos) or CORREDOR.has_point(pos))

	var dados = NavigationMeshSourceGeometryData2D.new()
	var r = Rect2(AREA)
	dados.add_traversable_outline(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]))
	for contorno in casa.opaque_to_polygons(Rect2i(Vector2i.ZERO, tamanho), 1.0):
		var mundo = PackedVector2Array()
		for v in contorno:
			mundo.append(Vector2(AREA.position) + v * PASSO)
		dados.add_obstruction_outline(mundo)

	var malha = NavigationPolygon.new()
	malha.agent_radius = 12.0
	NavigationServer2D.bake_from_source_geometry_data(malha, dados)
	var arquivo = house.get_node("level/navegacao/malha_fora").navigation_polygon.resource_path
	ResourceSaver.save(malha, arquivo)
	print("%s: %d polígonos" % [arquivo, malha.get_polygon_count()])
	quit()
