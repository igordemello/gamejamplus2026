extends Node2D

class_name House

var regionsHouse: Array[NavigationRegion2D] = []

# o level design (cenário, convidados, objetos, luzes, cômodos) fica em level, uma cena à parte
@onready var house_regions: Node2D = $level/comodos
# camera.gd, quem quiser chacoalhar a tela chama camera.tremer(forca)
@onready var camera = $camera
# ui_main.gd (contador de sustos)
@onready var ui = $UI_main
# pos.gd, o pós-processamento: pos.chutar(forca) dá um tranco de aberração cromática
@onready var pos = $pos/tela
@onready var noite: CanvasModulate = $noite
@onready var tutorial = $tutorial
# pentagrama da invocação e outros efeitos no chão (por baixo de todo mundo)
@onready var efeitos_chao: Node2D = $level/efeitos_chao
# a malha de dentro da casa (a da grama é outra região, no mesmo mapa)
@onready var malha_casa: NavigationRegion2D = $level/navegacao/malha_casa

@export var ponto_fuga: Marker2D
@export var chao: Sprite2D
# fantasmas e comida criados durante o jogo entram aqui pra ordenar com NPCs e paredes
@export var y_sort: Node2D

# cor da noite com a festa cheia e com todo mundo já ido embora: a casa escurece e avermelha
@export var cor_festa: Color = Color(0.42, 0.38, 0.6)
@export var cor_vazia: Color = Color(0.3, 0.16, 0.22)

# com quantos infartos cada inimigo chega pela porta (policial, padre, cientista)
@export var inimigos: Dictionary[int, PackedScene] = {}
# em segundos de partida: quando acaba amanhece, e quem ainda está na festa vai embora
@export var tempo_limite: float = 1080.0
# só sobraram inimigos, que não fogem: amanhece logo, senão a partida fica parada esperando o relógio
@export var tempo_so_inimigos: float = 90.0
# dois (npc ou fantasma) em cima um do outro por esse tempo: um deles muda de rumo
@export var tempo_sobreposicao: float = 20.0
@export var distancia_sobreposicao: float = 40.0
# objetivos: além de esvaziar a casa, precisa cumprir um deles
@export var quantos_marcados: int = 2
# "todos os cômodos ao mesmo tempo" = todos com susto dentro dessa janela, em segundos
@export var janela_comodos: float = 6.0
# só a primeira fase ensina: nas outras o tutorial nunca roda e a pausa não tem "Como jogar"
@export var tem_tutorial: bool = true

var npcs_no_comeco: int = 0
var acabou: bool = false
var tempo_partida: float = 0.0
var marcados: Array = []
var marcados_mortos: int = 0
var marcado_escapou: bool = false
var objetivo_marcados: bool = false
var objetivo_comodos: bool = false
var objetivo_policial: bool = false
var policia_chamada: bool = false
# mortes que já chamaram o inimigo delas
var chamados: Array[int] = []
var amanheceu: bool = false
# [a, b] -> segundos juntos
var sobrepostos: Dictionary = {}
var proxima_vigia: float = 0.0
# uma ação com mira está esperando o clique no mapa
var mirando: bool = false
# nome do cômodo -> tempo_partida do último susto nele
var ultimo_susto_comodo: Dictionary = {}
var ultima_morte: Vector2
# endless.gd (nó endless): ondas de convidados, time e pontos. null na campanha
var endless = null
# habilidades liberadas nesta partida (Fantasma.chave_de): o próximo fantasma igual já vem com elas
var liberadas: Dictionary = {}
# eh_parede é caro (olha vários sprites) e as paredes não mudam: cada pixel do chão já olhado fica
# guardado aqui (0 = não olhou, 1 = chão, 2 = parede)
var grade_parede: PackedByteArray = PackedByteArray()
var area_grade: Rect2i
# alcance livre em volta de um ponto (livres), pra quem fica parado não recalcular todo quadro
var vistas: Dictionary = {}

# antes dos filhos: os convidados do level pegam a casa daqui (Npc.house)
func _enter_tree() -> void:
	GameManager.house = self

func _ready() -> void:
	GameManager.comecar_partida()
	GameManager.som.tocar_musica("jogo")
	for region in house_regions.get_children():
		if region is NavigationRegion2D:
			# Cômodos só delimitam área; se ficarem ativos viram ilhas sobrepostas
			# à malha principal e os NPCs ficam presos dentro deles.
			region.enabled = false
			regionsHouse.append(region)
	npcs_no_comeco = get_tree().get_nodes_in_group("npc").size()
	noite.color = cor_festa
	var areas = preload("res://scripts/areas_chao.gd").new()
	efeitos_chao.add_child(areas)
	efeitos_chao.move_child(areas, 0)
	# no endless não tem objetivo nem tutorial: começa montando o time
	if GameManager.endless:
		endless = $endless
		endless.comecar(self)
	else:
		marcar_alvos()
		if tem_tutorial:
			tutorial.comecar(self, true)

func _process(delta: float) -> void:
	# quem a possuída está usando de corpo sai do grupo npc, mas ainda está na festa
	var restantes = get_tree().get_nodes_in_group("npc").size() + get_tree().get_nodes_in_group("possuido").size()
	var foram = 1.0 - restantes / float(maxi(npcs_no_comeco, 1))
	noite.color = noite.color.lerp(cor_festa.lerp(cor_vazia, clampf(foram, 0.0, 1.0)), minf(delta, 1.0))
	chamar_inimigos()
	# o endless tem o próprio relógio (as ondas) e o próprio fim (lotação)
	if not acabou and endless == null:
		# o relógio espera o tutorial acabar: ler não pode custar tempo
		if not tutorial.rodando():
			tempo_partida += delta
		if restantes > 0 and not amanheceu and get_tree().get_nodes_in_group("npc").all(func(n): return n.is_in_group("inimigo")):
			tempo_limite = minf(tempo_limite, tempo_partida + tempo_so_inimigos)
		if tempo_partida >= tempo_limite and not amanheceu:
			amanhecer()
		proxima_vigia -= delta
		if proxima_vigia <= 0.0:
			proxima_vigia = 0.5
			vigiar_sobreposicao(0.5)
		if npcs_no_comeco > 0 and restantes == 0:
			acabou = true
			terminar()

# vaso e interruptor só pegam o clique sem mira e sem o menu de ações aberto (aí o clique é dele)
func clique_livre() -> bool:
	return not mirando and not ui.get_node("menu_acoes").visible and not tutorial.bloqueia_mapa()

# moedas de um susto que subiu nível ou de um infarto (de: posição de tela de onde elas pulam).
# na campanha vale o que veio; no endless o endless infla (multiplicador, combo, crítico) e faz a festa
func ganhar_moedas(de: Vector2, sustos: int, mortes: int = 0) -> void:
	if endless:
		endless.ganhar_moedas(de, sustos, mortes)
		return
	GameManager.sustos += sustos
	GameManager.moedas_morte += mortes
	ui.ganhar_moedas(de, sustos, mortes)

# no endless, susto que subiu nível, fuga e infarto valem pontos
func pontuar(motivo: String) -> void:
	if endless:
		endless.pontuar(motivo)

func objetivo_cumprido() -> bool:
	return objetivo_marcados or objetivo_comodos or objetivo_policial

# o ponto da malha da casa mais perto. não usa o mapa inteiro: a grama está no mesmo mapa,
# e de cima de uma parede o mais perto podia ser do lado de fora
func ponto_na_casa(pos: Vector2) -> Vector2:
	return NavigationServer2D.region_get_closest_point(malha_casa.get_rid(), pos)

# npc com npc, npc com fantasma ou fantasma com fantasma colados há tempo demais: um deles muda de rumo
func vigiar_sobreposicao(passo: float) -> void:
	var todos = get_tree().get_nodes_in_group("npc") + get_tree().get_nodes_in_group("fantasma")
	var agora = {}
	for i in todos.size():
		for j in range(i + 1, todos.size()):
			if todos[i].global_position.distance_to(todos[j].global_position) >= distancia_sobreposicao:
				continue
			var par = [todos[i], todos[j]]
			var tempo = sobrepostos.get(par, 0.0) + passo
			if tempo >= tempo_sobreposicao and (todos[i].redirecionar() or todos[j].redirecionar()):
				continue
			agora[par] = tempo
	sobrepostos = agora

# acabou o tempo: todo mundo vai embora correndo (dá pra pegar quem ainda está passando)
func amanhecer() -> void:
	amanheceu = true
	ui.letreiro("AMANHECEU!", get_viewport().get_visible_rect().size * Vector2(0.42, 0.3))
	GameManager.som.tocar("objetivo")
	for npc in get_tree().get_nodes_in_group("npc"):
		npc.fugir()

# casa vazia: vitória se cumpriu algum objetivo, senão fim de festa
func terminar() -> void:
	# espera quem ainda está saindo pela porta ou caindo duro (e o inimigo, se chegou agora)
	while y_sort.find_children("*", "", true, false).any(func(c): return c is Npc):
		await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout
	# depois de amanhecer o relógio já zerou: o tempo de quem ainda estava saindo não conta
	$vitoria.mostrar(npcs_no_comeco - GameManager.mortes, GameManager.mortes, minf(tempo_partida, tempo_limite), objetivo_cumprido(), int(objetivo_marcados) + int(objetivo_comodos) + int(objetivo_policial))

# sorteia quem tem que morrer
func marcar_alvos() -> void:
	var novos = candidatos_a_marcado().slice(0, quantos_marcados)
	for npc in novos:
		npc.marcar()
		marcados.append(npc)
	ui.mostrar_marcados(novos)

# só quem um fantasma já liberado na loja consegue matar do coração (e ainda não está fugindo).
# os inimigos ficam de fora (o policial já tem objetivo próprio)
func candidatos_a_marcado() -> Array:
	var matadores = {}
	for card in ui.get_node("painel_fantasmas/lista").get_children():
		if not card.travada():
			matadores[card.tipo] = true
	var candidatos = get_tree().get_nodes_in_group("npc").filter(func(n):
		return not n.marcado and not n.is_in_group("inimigo") and n.current_estado != Npc.Estado.Foge and matadores.has(n.fraqueza))
	candidatos.shuffle()
	return candidatos

# todo susto que pegou em alguém passa aqui (objetivo dos cômodos)
func registrar_susto(pos_susto: Vector2) -> void:
	var comodo = comodo_em(pos_susto)
	if comodo == "":
		return
	ultimo_susto_comodo[comodo] = tempo_partida
	if comodos_assustados() == regionsHouse.size():
		objetivo_comodos = true

func comodos_assustados() -> int:
	return ultimo_susto_comodo.values().filter(func(t): return tempo_partida - t <= janela_comodos).size()

func registrar_morte(npc) -> void:
	ultima_morte = npc.global_position
	pontuar("morte")
	if npc.marcado:
		marcados_mortos += 1
		ui.marcar_retrato(npc, true)
		if marcados_mortos == quantos_marcados:
			objetivo_marcados = true
	if npc.is_in_group("policial"):
		objetivo_policial = true
	chamar_inimigos()

# olha o contador todo quadro: mudar GameManager.mortes no Remote do editor já chama o inimigo
func chamar_inimigos() -> void:
	# GameManager.sem_inimigos (pelo Remote, pra testar): quem já chegou some e ninguém mais vem
	if GameManager.sem_inimigos:
		for inimigo in get_tree().get_nodes_in_group("inimigo"):
			if inimigo.is_in_group("npc"):
				inimigo.remove_from_group("npc")
				npcs_no_comeco -= 1
				inimigo.queue_free()
		return
	for mortes in inimigos:
		if GameManager.mortes >= mortes and not chamados.has(mortes) and not amanheceu:
			chamar_inimigo(mortes)

# marcado fugiu vivo: outro convidado é marcado no lugar. só falha se não sobrar gente pra completar
func marcado_fugiu(npc) -> void:
	ui.marcar_retrato(npc, false)
	var candidatos = candidatos_a_marcado()
	if not candidatos.is_empty():
		candidatos[0].marcar()
		marcados.append(candidatos[0])
		ui.mostrar_marcados([candidatos[0]])
	var vivos = marcados.filter(func(n): return is_instance_valid(n) and n.is_in_group("npc"))
	marcado_escapou = marcados_mortos + vivos.size() < quantos_marcados

# o inimigo dessa quantidade de mortes entra pela porta da frente (Inimigo.chegar faz o resto)
func chamar_inimigo(mortes: int) -> void:
	chamados.append(mortes)
	var inimigo = inimigos[mortes].instantiate()
	inimigo.house = self
	# posição antes do add_child: com a navegação pronta, o _ready já guarda onde ele está
	inimigo.position = y_sort.to_local(ponto_fuga.global_position)
	y_sort.add_child(inimigo)
	npcs_no_comeco += 1
	if inimigo.is_in_group("policial"):
		policia_chamada = true
	inimigo.chegar()

# com quantas mortes chega a cena com esse nome ("policial"), pros textos
func mortes_para(nome: String) -> int:
	for mortes in inimigos:
		if inimigos[mortes].resource_path.get_file().get_basename() == nome:
			return mortes
	return 0

# susto por perto: as luzes do cômodo (ou a até 300 px) piscam
func piscar_luzes(pos_susto: Vector2, duracao: float) -> void:
	var comodo = comodo_em(pos_susto)
	for luz in get_tree().get_nodes_in_group("luz"):
		if luz.global_position.distance_to(pos_susto) < 300.0 or (comodo != "" and comodo_em(luz.global_position) == comodo):
			luz.piscar(duracao)

# nome do cômodo que contém pos, ou "" se não estiver em nenhum
func comodo_em(pos: Vector2) -> String:
	for region in regionsHouse:
		if Geometry2D.is_point_in_polygon(region.to_local(pos), region.navigation_polygon.get_outline(0)):
			return region.name
	return ""

# cada nome da lista vale como prefixo: "quarto" pega quarto, quarto2...
func comodo_proibido(pos: Vector2, proibidos: Array[String]) -> bool:
	var comodo = comodo_em(pos)
	return proibidos.any(func(p): return p != "" and comodo.begins_with(p))

# multiplicador dos sustos em pos: a música de circo do palhaço deixa o cômodo dela mais forte,
# e a armadura flutuando do cavaleiro, o raio em volta dele
func intensidade_susto(pos: Vector2) -> float:
	var comodo = comodo_em(pos)
	var intensidade = 1.0
	for palhaco in get_tree().get_nodes_in_group("musica"):
		if comodo != "" and palhaco.comodo_musica == comodo:
			intensidade = maxf(intensidade, palhaco.intensidade_musica)
	for cavaleiro in get_tree().get_nodes_in_group("levitacao"):
		if pos.distance_to(cavaleiro.global_position) <= cavaleiro.raio_levitacao and linha_livre(cavaleiro.global_position, pos):
			intensidade = maxf(intensidade, cavaleiro.intensidade_levitacao)
	return intensidade

# lado de fora: fora do chão da casa e sem parede em cima (as paredes de fora também contam)
func fora_de_casa(pos: Vector2) -> bool:
	if chao.is_pixel_opaque(chao.to_local(pos)):
		return false
	for sprite in get_tree().get_nodes_in_group("parede"):
		if sprite.is_pixel_opaque(sprite.to_local(pos)):
			return false
	return true

# nenhuma parede na reta de a até b (olha a cada 8 px). as pontas têm folga: quem está encostado
# na parede (a caveira na lareira, o cavaleiro na armadura) ainda enxerga o próprio cômodo
func linha_livre(a: Vector2, b: Vector2) -> bool:
	var distancia = a.distance_to(b)
	var d = 20.0
	while d < distancia - 20.0:
		if eh_parede(a.lerp(b, d / distancia)):
			return false
		d += 8.0
	return true

# direções da vista em volta de um ponto (de 3 em 3 graus)
const DIRECOES_VISTA = 120

# até onde dá pra ver saindo de centro na direção (unitária), no máximo "maximo", na conta do linha_livre:
# os primeiros 20 px não contam e a borda da parede é achada de pixel em pixel
func livre_ate(centro: Vector2, direcao: Vector2, maximo: float) -> float:
	var d = 20.0
	while d < maximo:
		if eh_parede(centro + direcao * d):
			var livre = maxf(d - 8.0, 20.0)
			for i in 3:
				var meio = (livre + d) / 2.0
				if eh_parede(centro + direcao * meio):
					d = meio
				else:
					livre = meio
			return livre
		d += 8.0
	return maximo

# o raio livre em cada uma das DIRECOES_VISTA em volta de centro (achatado < 1: elipse no chão),
# no máximo raio. é o que um susto que não atravessa parede pega dali
func livres(centro: Vector2, raio: float, achatado: float = 1.0) -> PackedFloat32Array:
	var chave = [Vector2i(centro.round()), raio, achatado]
	if vistas.has(chave):
		return vistas[chave]
	if vistas.size() > 64:
		vistas.clear()
	var lista = PackedFloat32Array()
	for i in DIRECOES_VISTA:
		var v = Vector2.from_angle(TAU * i / DIRECOES_VISTA) * Vector2(1.0, achatado)
		lista.append(livre_ate(centro, v.normalized(), raio * v.length()) / v.length())
	vistas[chave] = lista
	return lista

# a posição de um ângulo na lista de livres()
static func indice_vista(angulo: float) -> int:
	return posmod(roundi(angulo / TAU * DIRECOES_VISTA), DIRECOES_VISTA)

# o contorno do alcance em volta de centro, cortado onde a parede tapa: de "de" até "ate" (radianos;
# um cone) ou a volta inteira. "ate_raio" encolhe o contorno sem recalcular (anel crescendo)
func contorno_livre(centro: Vector2, raio: float, achatado: float = 1.0, de: float = 0.0, ate: float = TAU, ate_raio: float = INF) -> PackedVector2Array:
	var lista = livres(centro, raio, achatado)
	var passo = TAU / DIRECOES_VISTA
	var pontos = PackedVector2Array()
	var angulo = de
	while true:
		var r = minf(lista[indice_vista(angulo)], ate_raio)
		pontos.append(centro + Vector2.from_angle(angulo) * Vector2(1.0, achatado) * r)
		if angulo >= ate:
			return pontos
		angulo = minf((floorf(angulo / passo + 0.001) + 1.0) * passo, ate)
	return pontos

# pinta o contorno (de contorno_livre) a partir do centro, em fatias: o polígono pode ter pontos
# em linha reta (na parede) e o Godot não triangula isso direito
static func pintar_contorno(no: CanvasItem, centro: Vector2, pontos: PackedVector2Array, cor: Color) -> void:
	for i in pontos.size() - 1:
		no.draw_colored_polygon(PackedVector2Array([centro, pontos[i], pontos[i + 1]]), cor)

# parede = pixel opaco em qualquer sprite do grupo "parede", ou fora do chão
func eh_parede(pos: Vector2) -> bool:
	if grade_parede.is_empty():
		var area = chao.get_global_transform() * chao.get_rect()
		area_grade = Rect2i(Vector2i(area.position.floor()), Vector2i(area.size.ceil()) + Vector2i.ONE)
		grade_parede.resize(area_grade.size.x * area_grade.size.y)
	var p = Vector2i(pos.floor()) - area_grade.position
	if p.x < 0 or p.y < 0 or p.x >= area_grade.size.x or p.y >= area_grade.size.y:
		return true
	var i = p.y * area_grade.size.x + p.x
	if grade_parede[i] == 0:
		grade_parede[i] = 2 if olhar_parede(pos) else 1
	return grade_parede[i] == 2

func olhar_parede(pos: Vector2) -> bool:
	if not chao.is_pixel_opaque(chao.to_local(pos)):
		return true
	for sprite in get_tree().get_nodes_in_group("parede"):
		if sprite.is_pixel_opaque(sprite.to_local(pos)):
			return true
	return false
