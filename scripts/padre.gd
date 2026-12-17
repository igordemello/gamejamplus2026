extends Inimigo

# Reza: vai até o convidado com mais medo e reza. todo mundo no círculo em volta dele perde alivio
# pontos da barra de medo (25% dela). o nível não desce

@export var raio_reza: float = 170.0
@export var alivio: float = 25.0
# só vai atrás de quem tem pelo menos isso de medo na barra
@export var medo_minimo: float = 15.0

# o círculo no chão fica em efeitos_chao, por baixo de todo mundo
var circulo: Node2D
# 0 a 1: o círculo aceso (enche no preparo e apaga depois do amém); a onda do amém abrindo (-1 = nenhuma)
var luz_circulo: float = 0.0
var onda: float = -1.0
# cruzinhas subindo de quem foi aliviado: [posição, idade]
var cruzes: Array = []
static var som_coro: AudioStreamWAV
static var som_sino: AudioStreamWAV

func _ready() -> void:
	super()
	circulo = Node2D.new()
	circulo.material = BRILHO
	circulo.draw.connect(_desenhar_circulo)
	house.efeitos_chao.add_child(circulo)
	circulo.global_position = Vector2.ZERO
	tree_exiting.connect(circulo.queue_free)
	if som_coro == null:
		som_coro = SOM.gerar_som(1.8, onda_coro)
		som_sino = SOM.gerar_som(2.2, onda_sino)

func _process(delta: float) -> void:
	super(delta)
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	var aceso = clampf(preparando / preparo, 0.0, 1.0) if preparando >= 0.0 else 0.0
	luz_circulo = maxf(aceso, move_toward(luz_circulo, 0.0, 1.4 * real))
	if onda >= 0.0:
		onda += real * 1.6
		if onda > 1.0:
			onda = -1.0
	for cruz in cruzes:
		cruz[1] += real
	cruzes = cruzes.filter(func(cruz): return cruz[1] < 1.2)
	circulo.queue_redraw()

func procurar_alvo() -> Node2D:
	var melhor: Node2D = null
	for npc in get_tree().get_nodes_in_group("npc"):
		if alvo_valido(npc) and npc.barra_susto >= medo_minimo and (melhor == null or npc.barra_susto > melhor.barra_susto):
			melhor = npc
	return melhor

func alvo_valido(quem: Node2D) -> bool:
	return is_instance_valid(quem) and quem.is_in_group("npc") and not quem.is_in_group("inimigo") and quem.current_estado != Estado.Foge

func preparar() -> void:
	tocar_gerado(som_coro, -12.0)

func usar(_quem: Node2D) -> bool:
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc == self or not no_circulo(npc.global_position):
			continue
		npc.barra_susto = maxf(npc.barra_susto - alivio, 0.0)
		npc.medidor.scale = Vector2(1.5, 1.5)
		npc.sprite.modulate = Color(1.8, 1.6, 1.1)
		npc.create_tween().tween_property(npc.sprite, "modulate", Color.WHITE, 0.6)
		cruzes.append([npc.global_position + Vector2(0, -130), 0.0])
		Onomatopeia.soltar("-%d" % alivio, npc.global_position + Vector2(randf_range(-20.0, 20.0), -175.0), Color(1, 0.92, 0.65), 2.5)
	Onomatopeia.soltar("AMEM!", global_position + Vector2(0, -225), cor_aura.lerp(Color.WHITE, 0.35), 5.0)
	onda = 0.0
	tocar_gerado(som_sino, -16.0, 2.0)
	GameManager.hitstop(0.05)
	house.camera.tremer(3.0)
	house.camera.chutar(0.02)
	house.pos.chutar(2.0)
	return true

func som_de_chegada() -> void:
	tocar_gerado(som_sino, -8.0)

# no chão: o círculo se desenhando no preparo (o anel corre em volta e as cruzes acendem uma a uma)
# e a onda do amém abrindo
func _desenhar_circulo() -> void:
	if luz_circulo <= 0.01 and onda < 0.0:
		return
	var a = luz_circulo * alfa
	var feito = clampf(preparando / preparo, 0.0, 1.0) if preparando >= 0.0 else 1.0
	# o círculo é uma elipse no chão e para na parede (a reza também: no_circulo)
	var centro = global_position
	var maximo = raio_reza + 30.0
	var contorno = house.contorno_livre(centro, maximo, 0.5, 0.0, TAU, raio_reza)
	House.pintar_contorno(circulo, centro, contorno, Color(cor_aura, 0.1 * a))
	circulo.draw_polyline(house.contorno_livre(centro, maximo, 0.5, 0.0, TAU, raio_reza - 14.0), Color(cor_aura, 0.35 * a), 2.0)
	circulo.draw_polyline(house.contorno_livre(centro, maximo, 0.5, -PI / 2.0, -PI / 2.0 + TAU * feito, raio_reza), Color(cor_aura, 0.9 * a), 4.0)
	if onda >= 0.0:
		circulo.draw_polyline(house.contorno_livre(centro, maximo, 0.5, 0.0, TAU, raio_reza * onda), Color(1, 0.95, 0.8, (1.0 - onda) * alfa), 3.0 + 12.0 * (1.0 - onda))
	var livre = house.livres(centro, maximo, 0.5)
	for i in 8:
		if i / 8.0 > feito:
			break
		var angulo = -PI / 2.0 + TAU * i / 8.0 + tempo_fx * 0.3
		if livre[House.indice_vista(angulo)] >= raio_reza + 24.0:
			circulo.draw_set_transform(centro + Vector2.from_angle(angulo) * Vector2(1.0, 0.5) * (raio_reza + 16.0), 0.0, Vector2(1.0, 0.5))
			desenhar_cruz(circulo, Vector2.ZERO, Color(cor_aura, a), 1.4)
	circulo.draw_set_transform(centro, 0.0, Vector2(1.0, 0.5))
	desenhar_cruz(circulo, Vector2.ZERO, Color(cor_aura, 0.6 * a), 2.5)
	circulo.draw_set_transform(Vector2.ZERO)

# dentro da elipse desenhada no chão e sem parede no meio
func no_circulo(pos: Vector2) -> bool:
	return ((pos - global_position) * Vector2(1.0, 2.0)).length() <= raio_reza and house.linha_livre(global_position, pos)

# por cima: a coluna de luz descendo nele enquanto reza e as cruzinhas subindo de quem foi aliviado
func _desenhar_acima() -> void:
	super()
	if luz_circulo > 0.01:
		var a = luz_circulo * alfa
		for i in 3:
			var largura = (12.0 + i * 14.0) * (0.5 + 0.5 * luz_circulo)
			acima.draw_rect(Rect2(-largura / 2.0, -460.0, largura, 460.0 + altura_sprite), Color(cor_aura, 0.12 * a))
		acima.draw_rect(Rect2(-2.0, -460.0, 4.0, 460.0 + altura_sprite), Color(1, 0.97, 0.85, 0.35 * a))
	for cruz in cruzes:
		var t = cruz[1] / 1.2
		desenhar_cruz(acima, cruz[0] - global_position + Vector2(roundf(sin(t * 8.0) * 4.0), -t * 70.0), Color(1, 0.95, 0.75, (1.0 - t) * alfa), 1.0)

static func desenhar_cruz(no: CanvasItem, centro: Vector2, cor: Color, tamanho: float) -> void:
	no.draw_rect(Rect2(centro + Vector2(-2, -8) * tamanho, Vector2(4, 16) * tamanho), cor)
	no.draw_rect(Rect2(centro + Vector2(-6, -4) * tamanho, Vector2(12, 4) * tamanho), cor)

# acorde de "aaah" com vibrato, entrando devagar
static func onda_coro(t: float) -> float:
	var volume = minf(t / 0.35, 1.0) * clampf((1.8 - t) / 0.6, 0.0, 1.0)
	var soma = 0.0
	for f in [220.0, 277.2, 329.6, 440.0]:
		var fase = TAU * f * t + 0.25 * sin(TAU * 5.0 * t + f)
		soma += sin(fase) + 0.35 * sin(2.0 * fase)
	return soma * 0.1 * volume

# sino de igreja: parciais desafinadas, cada uma sumindo no seu tempo
static func onda_sino(t: float) -> float:
	var soma = 0.0
	for p in [[0.5, 1.2], [1.0, 2.0], [1.19, 2.6], [1.5, 3.2], [2.0, 4.0], [2.74, 5.5]]:
		soma += sin(TAU * 330.0 * p[0] * t) * exp(-t * p[1])
	return soma * 0.16 * minf(t / 0.005, 1.0)
