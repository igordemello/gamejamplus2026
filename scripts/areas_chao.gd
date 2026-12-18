extends Node2D

# desenhado no chão, por baixo de todo mundo: o alcance das ações do fantasma (de leve) e,
# arrastando uma carta, os lugares onde ela pode cair. a casa cria isso em efeitos_chao

const SEM_LUZ = preload("res://assets/sem_luz.tres")
# tamanho de cada quadradinho do lugar onde a carta pode cair
const CELULA = 24.0
const MARCA = preload("res://scripts/marca_atracao.gd")

var area_jogo: Control
var menu_acoes: Control
var tempo: float = 0.0
var mostrando: bool = false
# [área, força]
var areas: Array = []
# os quadradinhos só são desenhados uma vez por carta; depois só o alfa pulsa
var carta_atual: Variant = null
var celulas: PackedVector2Array = PackedVector2Array()
var no_celulas: Node2D

func _ready() -> void:
	material = SEM_LUZ
	var ui = GameManager.house.ui
	area_jogo = ui.get_node("area_jogo")
	menu_acoes = ui.get_node("menu_acoes")
	no_celulas = Node2D.new()
	no_celulas.material = SEM_LUZ
	no_celulas.use_parent_material = false
	no_celulas.draw.connect(desenhar_celulas)
	no_celulas.hide()
	add_child(no_celulas)

func _process(delta: float) -> void:
	tempo += minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	atualizar_carta()
	areas = areas_de_agora()
	# a levitação do cavaleiro fica marcada de leve enquanto dura
	for cavaleiro in get_tree().get_nodes_in_group("levitacao"):
		areas.append([cavaleiro.area_raio(cavaleiro.raio_levitacao), 0.35])
	# a prévia da corrente muda todo quadro
	var poder = GameManager.house.ui.poder
	var previa = poder.etapa == poder.Etapa.EscolheLugar
	if not areas.is_empty() or mostrando or previa:
		queue_redraw()
	mostrando = not areas.is_empty() or previa

func atualizar_carta() -> void:
	var viewport = get_viewport()
	var carta = viewport.gui_get_drag_data() if viewport.gui_is_dragging() else null
	if not (is_instance_valid(carta) and carta.get("cena") != null):
		carta = null
	# escolhendo pra onde mover: os mesmos quadradinhos, pela regra do próprio fantasma
	var movendo = area_jogo.mira_fantasma
	if is_instance_valid(movendo) and area_jogo.mira_acao == movendo.acao_mover:
		carta = movendo
	# o poder de atrair, escolhendo o lugar
	var poder = GameManager.house.ui.poder
	if poder.etapa == poder.Etapa.EscolheLugar:
		carta = poder
	if carta != carta_atual:
		carta_atual = carta
		no_celulas.visible = carta != null
		if carta:
			calcular_celulas(carta)
			no_celulas.queue_redraw()
			# carta que só cabe lá fora: mostra o lado de fora pra dar onde soltar
			if carta.fora_de_casa and carta.get("cena") != null:
				GameManager.house.camera.mostrar_exterior()
	if carta:
		no_celulas.modulate.a = 0.75 + 0.25 * sin(tempo * 5.0)

# o mapa inteiro em quadradinhos, pela mesma regra de quem deixa soltar a carta
func calcular_celulas(carta: Variant) -> void:
	celulas = PackedVector2Array()
	# a possuída vai em cima de gente, que anda: quem dá aparece com o anel (area_jogo)
	if carta.get("sanidade_possuir"):
		return
	var chao: Sprite2D = GameManager.house.chao
	var limite = chao.get_global_transform() * chao.get_rect()
	var y = limite.position.y - 200.0
	while y < limite.end.y + 200.0:
		var x = limite.position.x - 200.0
		while x < limite.end.x + 200.0:
			if area_jogo.pode_soltar_em(carta, Vector2(x, y) + Vector2.ONE * CELULA / 2.0):
				celulas.append(Vector2(x, y))
			x += CELULA
		y += CELULA

func desenhar_celulas() -> void:
	for canto in celulas:
		no_celulas.draw_rect(Rect2(canto + Vector2.ONE, Vector2.ONE * (CELULA - 2.0)), Color(1, 1, 1, 0.13))

# mirando: o alcance da mira. no menu: a ação escolhida, ou de leve todas. com o mouse em cima: de leve todas
func areas_de_agora() -> Array:
	if is_instance_valid(area_jogo.mira_fantasma):
		if area_jogo.mira_acao == area_jogo.mira_fantasma.acao_mover:
			return []
		return [[area_jogo.mira_fantasma.area_de(area_jogo.mira_acao), 1.0]]
	var fantasma = menu_acoes.fantasma
	if is_instance_valid(fantasma):
		var escolhida = menu_acoes.acao_no_mouse()
		if escolhida == fantasma.acao_mover and escolhida != null:
			return []
		if escolhida:
			return [[fantasma.area_de(escolhida), 1.0]]
		return todas_de(fantasma, 0.5)
	if get_viewport().gui_is_dragging():
		return []
	for outro in get_tree().get_nodes_in_group("fantasma"):
		if outro.no_hover:
			return todas_de(outro, 0.5)
	return []

func todas_de(fantasma: Node, forca: float) -> Array:
	var lista = []
	for acao in fantasma.acoes:
		if acao != fantasma.acao_mover:
			lista.append([fantasma.area_de(acao), forca])
	return lista

func _draw() -> void:
	var poder = GameManager.house.ui.poder
	if poder.etapa == poder.Etapa.EscolheLugar and is_instance_valid(poder.escolhido):
		# corrente frouxa do convidado até o mouse, e o círculo de onde ele vai parar
		var mouse_mundo = GameManager.house.get_global_mouse_position()
		var cor = Color(1, 0.3, 0.25) if poder.no_mapa_ok else Color(0.5, 0.5, 0.5, 0.7)
		var pe = poder.escolhido.global_position
		MARCA.desenhar_corrente_caminho(self, pe, mouse_mundo, pe + Vector2(0, -55), mouse_mundo, cor, tempo, 0.8)
		var raio = MARCA.RAIO * (1.0 + 0.06 * sin(tempo * 6.0))
		draw_polyline(GameManager.house.contorno_livre(mouse_mundo, MARCA.RAIO * 1.06, 0.5, 0.0, TAU, raio), cor, 4.0, true)
	var pulso = 0.5 + 0.5 * sin(tempo * 2.6)
	for item in areas:
		var area: Dictionary = item[0]
		var cor = Color.WHITE.lerp(Color(0.72, 0.72, 0.72), pulso)
		cor.a = item[1] * lerpf(0.15, 0.11, pulso)
		if area.has("comodo"):
			desenhar_comodo(area.comodo, cor)
		elif area.has("raio"):
			desenhar_vista(area, cor)

# {"centro", "raio"} e, num cone, "direcao" e "abertura": até onde a parede deixa (o susto não passa dela);
# {"atravessa": true} é o círculo inteiro
func desenhar_vista(area: Dictionary, cor: Color) -> void:
	var house = GameManager.house
	var cone = area.has("direcao")
	var meio = area.direcao.angle() if cone else 0.0
	var abertura = area.abertura if cone else TAU
	var atravessa = area.get("atravessa", false)
	var raios = PackedFloat32Array() if atravessa else house.livres(area.centro, area.raio)
	# Interpola as amostras da visibilidade para não desenhar quinas a cada raio.
	# A última faixa perde opacidade até sumir, sem linha de contorno.
	var amostras = maxi(2, ceili(abertura / TAU * 360.0))
	var vertices = PackedVector2Array([area.centro])
	var cores = PackedColorArray([Color(cor, 0.0) if cone else cor])
	var indices = PackedInt32Array()
	for i in range(amostras + 1):
		var angulo = meio - abertura / 2.0 + abertura * i / amostras
		var raio: float = area.raio if atravessa else raio_interpolado(raios, angulo)
		var direcao = Vector2.from_angle(angulo)
		var cor_interna = cor
		if cone:
			var distancia_lateral = sin(minf(abertura * mini(i, amostras - i) / amostras, PI / 2.0)) * raio
			cor_interna.a *= smoothstep(0.0, 9.0, distancia_lateral)
		var miolo = minf(raio * 0.4, 6.0)
		var borda = maxf(raio - 9.0, miolo)
		for r in [miolo, borda, raio]:
			vertices.append(area.centro + direcao * r)
		cores.append(cor_interna)
		cores.append(cor_interna)
		cores.append(Color(cor, 0.0))
		if i == 0:
			continue
		var a = 1 + (i - 1) * 3
		var b = a + 3
		indices.append_array(PackedInt32Array([0, a, b, a, a + 1, b, b, a + 1, b + 1,
			a + 1, a + 2, b + 1, b + 1, a + 2, b + 2]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, vertices, cores)

func raio_interpolado(raios: PackedFloat32Array, angulo: float) -> float:
	var amostra = fposmod(angulo, TAU) * raios.size() / TAU
	var i = floori(amostra) % raios.size()
	var seguinte = (i + 1) % raios.size()
	# Uma média suave limitada a poucos pixels conserva os cortes das paredes.
	var a = lerpf(raios[i], (raios[posmod(i - 1, raios.size())] + raios[seguinte]) * 0.5, 0.25)
	var b = lerpf(raios[seguinte], (raios[i] + raios[(i + 2) % raios.size()]) * 0.5, 0.25)
	a = clampf(a, raios[i] - 5.0, raios[i])
	b = clampf(b, raios[seguinte] - 5.0, raios[seguinte])
	return lerpf(a, b, amostra - floorf(amostra))

func desenhar_comodo(nome: String, cor: Color) -> void:
	for regiao in GameManager.house.regionsHouse:
		if regiao.name == nome:
			var pontos = PackedVector2Array()
			for ponto in regiao.navigation_polygon.get_outline(0):
				pontos.append(regiao.to_global(ponto))
			draw_colored_polygon(pontos, cor)
