@tool
extends RefCounted

# Exporta o .aseprite de uma fase (um PNG por camada, em <pasta do .aseprite>/<nome dele>/)
# e põe cada camada como um Sprite2D no level. Quem chama é o plugin.gd.

# mude aqui se o Aseprite estiver em outro lugar
const ASEPRITE = "C:/Program Files (x86)/Steam/steamapps/common/Aseprite/Aseprite.exe"
const LUA = "res://addons/fase_aseprite/exportar.lua"

# Hospital.aseprite -> Hospital/
static func pasta(arquivo: String) -> String:
	return arquivo.get_basename()

static func dados(arquivo: String) -> Dictionary:
	var json = pasta(arquivo) + "/camadas.json"
	if not FileAccess.file_exists(json):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(json))

# roda o Aseprite se o .aseprite mudou desde a última exportação (o md5 fica no camadas.json)
static func exportar(arquivo: String) -> bool:
	var md5 = FileAccess.get_md5(arquivo)
	if dados(arquivo).get("md5") == md5:
		return false
	if not FileAccess.file_exists(ASEPRITE):
		push_warning("fase_aseprite: não achei o Aseprite em %s (mude ASEPRITE em fase_aseprite.gd)" % ASEPRITE)
		return false
	var saida = []
	OS.execute(ASEPRITE, ["-b", ProjectSettings.globalize_path(arquivo),
		"--script-param", "saida=" + ProjectSettings.globalize_path(pasta(arquivo)),
		"--script-param", "md5=" + md5,
		"--script", ProjectSettings.globalize_path(LUA)], saida, true)
	for linha in saida:
		if linha.strip_edges() != "":
			print("fase_aseprite: ", linha.strip_edges())
	return dados(arquivo).get("md5") == md5

# o grupo do Aseprite diz pra onde a camada vai. no ysort, camada que começa com "parede" é parede
static func pai_de(camada: Dictionary) -> String:
	if camada.grupo == "ysort":
		return "ysort/paredes" if camada.nome.begins_with("parede") else "ysort/moveis"
	return camada.grupo

# cada camada vira um Sprite2D com o nome dela. a posição é a base do desenho (o pixel mais de baixo),
# que é o que o y-sort usa. só textura e posição mudam: grupos, scripts e escala que você puser no nó ficam.
# o nó pode ir pra dentro de outro nó da pasta (como a rua, num Node2D esticado): aí fica onde você pôs
static func atualizar(level: Node, arquivo: String) -> void:
	var itens = {}
	for camada in dados(arquivo).camadas:
		var pai = level.get_node(pai_de(camada))
		var no = pai.get_node_or_null(NodePath(camada.nome))
		if no == null:
			no = pai.find_child(camada.nome, true, false)
		if no == null:
			no = Sprite2D.new()
			no.name = camada.nome
			no.centered = false
			no.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			# parede entra no eh_parede; móvel fica fora da malha de navegação
			if pai.name == "moveis":
				no.add_to_group("movel", true)
			elif pai.name != "fundo":
				no.add_to_group("parede", true)
			pai.add_child(no)
			no.owner = level
		no.texture = load("%s/%s/%s.png" % [pasta(arquivo), camada.grupo, camada.nome])
		# esticado à mão (como o asfalto) ou dentro de outro nó: fica onde você pôs, só a textura muda
		if no.scale == Vector2.ONE and no.get_parent() == pai:
			no.offset = Vector2(0, -camada.h)
			no.position = Vector2(camada.x, camada.y + camada.h)
		# fora do ysort quem desenha por cima é quem vem depois (dentro de outro nó, quem conta é esse nó)
		if camada.grupo != "ysort":
			var item = no
			while item.get_parent() != pai:
				item = item.get_parent()
			if not itens.get_or_add(pai, []).has(item):
				itens[pai].append(item)
	# as camadas ficam na ordem do Aseprite, nos lugares que já ocupavam:
	# o que não é camada (como a neblina) não sai do lugar
	for pai in itens:
		var lista = pai.get_children()
		var lugares = itens[pai].map(func(i): return lista.find(i))
		lugares.sort()
		for k in lugares.size():
			lista[lugares[k]] = itens[pai][k]
		for k in lista.size():
			pai.move_child(lista[k], k)
	# camada que saiu do Aseprite (apagada ou renomeada): o nó com o PNG dela sai junto.
	# cópia de uma camada que existe (como a rua espelhada) fica
	var pngs = dados(arquivo).camadas.map(func(c): return "%s/%s/%s.png" % [pasta(arquivo), c.grupo, c.nome])
	for no in level.find_children("*", "Sprite2D", true, false):
		if no.texture and no.texture.resource_path.begins_with(pasta(arquivo) + "/") and not pngs.has(no.texture.resource_path):
			no.get_parent().remove_child(no)
			no.queue_free()

# apaga o PNG de camada que saiu do Aseprite (depois de o level largar ele)
static func limpar(arquivo: String) -> void:
	var feitos = dados(arquivo).camadas.map(func(c): return "%s/%s.png" % [c.grupo, c.nome])
	for grupo in DirAccess.get_directories_at(pasta(arquivo)):
		for f in DirAccess.get_files_at(pasta(arquivo) + "/" + grupo):
			if f.get_extension() == "png" and not feitos.has(grupo + "/" + f):
				var png = ProjectSettings.globalize_path("%s/%s/%s" % [pasta(arquivo), grupo, f])
				DirAccess.remove_absolute(png)
				DirAccess.remove_absolute(png + ".import")

# o mesmo, com o level fechado: abre o arquivo, atualiza e salva
static func atualizar_arquivo(arquivo: String, cena: String) -> void:
	var level = ResourceLoader.load(cena, "", ResourceLoader.CACHE_MODE_IGNORE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	atualizar(level, arquivo)
	var pacote = PackedScene.new()
	pacote.pack(level)
	ResourceSaver.save(pacote, cena)
	level.free()
