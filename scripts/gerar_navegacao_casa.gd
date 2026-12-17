extends SceneTree

# Gera a malha de navegação de dentro da casa (o .tres do level/navegacao/malha_casa), a partir das próprias
# paredes (House.eh_parede: o chão e as peças do grupo "parede", inclusive o layoutcasa.png).
# Quem anda nela tem a origem no pé: npcs e fantasmas. Não dá pra fazer pelo botão Bake do editor
# (o cenário são sprites, não tem colisão). Rode de novo se mudar o formato da casa (sem a fase no fim, é a casa):
#   godot --headless --path . --script res://scripts/gerar_navegacao_casa.gd -- res://scene/fases/hospital/hospital.tscn
# A área varrida (area_casa) e a saída pela porta da frente até o ponto_fuga (corredor: fica além do chão,
# mas é por onde quem foge vai embora) são metadata do nó navegacao do level.

const PASSO = 4
# folga entre o pé de quem anda e a parede
const RAIO = 12.0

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
	AREA = house.get_node("level/navegacao").get_meta("area_casa")
	CORREDOR = house.get_node("level/navegacao").get_meta("corredor")

	var tamanho = AREA.size / PASSO
	var parede = {}
	for y in tamanho.y:
		for x in tamanho.x:
			var pos = Vector2(AREA.position + Vector2i(x, y) * PASSO) + Vector2.ONE * PASSO / 2.0
			if (house.eh_parede(pos) or movel(house, pos)) and not CORREDOR.has_point(pos):
				parede[Vector2i(x, y)] = true

	# de fora = parede ligada à borda da área. o resto (chão e paredes soltas no meio) é a casa
	var fora = {}
	var pilha: Array[Vector2i] = []
	for x in tamanho.x:
		pilha.append(Vector2i(x, 0))
		pilha.append(Vector2i(x, tamanho.y - 1))
	for y in tamanho.y:
		pilha.append(Vector2i(0, y))
		pilha.append(Vector2i(tamanho.x - 1, y))
	while not pilha.is_empty():
		var c = pilha.pop_back()
		if fora.has(c) or not parede.has(c):
			continue
		fora[c] = true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			pilha.append(c + d)

	var casa = BitMap.new()
	casa.create(tamanho)
	var soltas = BitMap.new()
	soltas.create(tamanho)
	for y in tamanho.y:
		for x in tamanho.x:
			var c = Vector2i(x, y)
			casa.set_bit(x, y, not fora.has(c))
			soltas.set_bit(x, y, parede.has(c) and not fora.has(c))

	var dados = NavigationMeshSourceGeometryData2D.new()
	for contorno in casa.opaque_to_polygons(Rect2i(Vector2i.ZERO, tamanho), 1.0):
		dados.add_traversable_outline(para_mundo(contorno))
	for contorno in soltas.opaque_to_polygons(Rect2i(Vector2i.ZERO, tamanho), 1.0):
		dados.add_obstruction_outline(para_mundo(contorno))

	var malha = NavigationPolygon.new()
	malha.agent_radius = RAIO
	NavigationServer2D.bake_from_source_geometry_data(malha, dados)
	var arquivo = house.malha_casa.navigation_polygon.resource_path
	ResourceSaver.save(malha, arquivo)
	print("%s: %d polígonos" % [arquivo, malha.get_polygon_count()])
	quit()

# móveis grandes (grupo "movel": mesa, cama, fogão...) também ficam fora da malha, senão a gente anda por cima.
# não são parede (eh_parede): os que quebram somem e viajam com o diabrete, e a malha é fixa
func movel(house, pos: Vector2) -> bool:
	for sprite in house.get_tree().get_nodes_in_group("movel"):
		if sprite.is_pixel_opaque(sprite.to_local(pos)):
			return true
	return false

func para_mundo(contorno: PackedVector2Array) -> PackedVector2Array:
	var mundo = PackedVector2Array()
	for v in contorno:
		mundo.append(Vector2(AREA.position) + v * PASSO)
	return mundo
