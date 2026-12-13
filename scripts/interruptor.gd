extends Node2D

# interruptor de luz na parede: segurando, a luz do cômodo fica piscando e todo mundo lá dentro leva susto.
# é o primo do objeto levitável (susto sem fantasma, nunca expulsa ninguém). o desenho ainda é um quadradinho amarelo,
# e os sons são feitos na hora: trocar por arte e mp3 quando tiver

const AMARELO = Color(1.0, 0.85, 0.2)
const PAPEL = Color(0.86, 0.84, 0.76)
const TAMANHO = Vector2(18, 26)

# o cômodo (em houseRegions) que ele apaga
@export var comodo: NavigationRegion2D
@export var tipo_susto: String = "luz"
@export var pontos_susto: int = 15
# igual ao levitável: a partir desse nível quase não faz efeito
@export var nivel_fraco: int = 2
@export var pontos_susto_fraco: int = 3
@export var intervalo_susto: float = 1.0
# segundos segurando até o pisca-pisca chegar no máximo
@export var tempo_carga: float = 1.5

static var som_clique: AudioStreamWAV
static var som_zumbido: AudioStreamWAV
# degradê retangular: cheio no meio e sumindo na borda, esticado em cima do cômodo pro escuro e pro relâmpago
static var sombra: GradientTexture2D

var segurando: bool = false
var tempo: float = 0.0
var tempo_susto: float = 0.0
var primeiro_susto: bool = false
# o cômodo apagado (0 a 1) e o relâmpago branco de cada susto
var escuro: float = 0.0
var clarao: float = 0.0
var realce: float = 0.0
# tranco do botão no clique
var amasso: float = 0.0
# [posição, velocidade, vida]
var faiscas: Array = []
# onde o degradê é desenhado: o cômodo com folga, pra parede ficar no meio do sumiço
var area: Rect2
var estalo: AudioStreamPlayer
var zumbido: AudioStreamPlayer

func _ready() -> void:
	add_to_group("interruptor")
	# o quadradinho e o pisca-pisca não pegam a cor da noite
	material = preload("res://assets/sem_luz.tres")
	if som_clique == null:
		som_clique = gerar_som(0.06, func(t): return (randf() * 2.0 - 1.0) * exp(-t * 300.0) * 0.7 + sin(t * TAU * 1800.0) * exp(-t * 180.0) * 0.5)
		# 100 Hz de lâmpada falhando, com chiado; 0,2 s fecha 20 ondas, então o loop não estala
		som_zumbido = gerar_som(0.2, func(t): return 0.25 * signf(sin(t * TAU * 100.0)) + 0.2 * sin(t * TAU * 200.0) + (randf() * 2.0 - 1.0) * 0.1, true)
	estalo = AudioStreamPlayer.new()
	estalo.stream = som_clique
	estalo.volume_db = -10.0
	add_child(estalo)
	zumbido = AudioStreamPlayer.new()
	zumbido.stream = som_zumbido
	zumbido.volume_db = -24.0
	add_child(zumbido)
	var pontos = comodo.navigation_polygon.get_outline(0)
	area = Rect2(comodo.to_global(pontos[0]), Vector2.ZERO)
	for ponto in pontos:
		area = area.expand(comodo.to_global(ponto))
	area = Rect2(area.get_center() - area.size / 1.7, area.size / 0.85)
	if sombra == null:
		var degrade = Gradient.new()
		degrade.offsets = [0.0, 0.6, 1.0]
		degrade.colors = [Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]
		degrade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		sombra = GradientTexture2D.new()
		sombra.gradient = degrade
		sombra.fill = GradientTexture2D.FILL_SQUARE
		sombra.fill_from = Vector2(0.5, 0.5)
		sombra.fill_to = Vector2(1.0, 0.5)

func _process(delta: float) -> void:
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	realce = lerpf(realce, 1.0 if segurando or mouse_em_cima() else 0.0, minf(15.0 * real, 1.0))
	amasso = move_toward(amasso, 0.0, 6.0 * real)
	clarao = move_toward(clarao, 0.0, 4.0 * real)
	if segurando:
		tempo += delta
		var carga = minf(tempo / tempo_carga, 1.0)
		# lâmpada falhando: apaga e acende sem ritmo, cada vez mais rápido e mais tempo apagada
		var velocidade = lerpf(9.0, 24.0, carga)
		var apagada = sin(tempo * velocidade) + sin(tempo * velocidade * 1.73 + 1.0) > lerpf(0.8, -0.4, carga)
		escuro = 1.0 if apagada else move_toward(escuro, 0.0, 12.0 * real)
		if apagada and clarao < 0.3:
			for luz in luzes_do_comodo():
				luz.apagar(0.05)
		zumbido.pitch_scale = 1.0 + 0.5 * carga
		zumbido.volume_db = -24.0 + (8.0 if apagada else 0.0)
		GameManager.house.camera.tremer(1.5 * carga)
		if randf() < (3.0 + 15.0 * carga) * real:
			soltar_faisca(1.0)
		tempo_susto += delta
		if tempo_susto >= intervalo_susto:
			tempo_susto = 0.0
			assustar()
	else:
		escuro = move_toward(escuro, 0.0, 3.0 * real)

	for f in faiscas:
		f[1].y += 500.0 * real
		f[0] += f[1] * real
		f[2] -= 2.5 * real
	faiscas = faiscas.filter(func(f): return f[2] > 0.0)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and mouse_em_cima() and not GameManager.house.mirando:
			ligar()
		elif not event.pressed and segurando:
			desligar()

func mouse_em_cima() -> bool:
	return Rect2(-TAMANHO / 2.0 - Vector2(6, 6), TAMANHO + Vector2(12, 12)).has_point(get_local_mouse_position())

# clicou: a luz do cômodo corta na hora, com estalo, faísca e tranco
func ligar() -> void:
	segurando = true
	primeiro_susto = true
	tempo = 0.0
	tempo_susto = 0.0
	amasso = 1.0
	escuro = 1.0
	estalo.pitch_scale = 1.0
	estalo.play()
	zumbido.play()
	Onomatopeia.soltar("CLICK!", global_position + Vector2(0, -34), PAPEL, 2.5)
	for i in 8:
		soltar_faisca(1.5)
	var house = GameManager.house
	house.camera.tremer(3.0)
	house.camera.chutar(0.02)
	house.pos.chutar(2.0)

func desligar() -> void:
	segurando = false
	amasso = 1.0
	estalo.pitch_scale = 0.8
	estalo.play()
	zumbido.stop()

# a cada intervalo: relâmpago no cômodo e susto em quem está lá dentro
func assustar() -> void:
	var house = GameManager.house
	for npc in get_tree().get_nodes_in_group("npc"):
		if house.comodo_em(npc.global_position) == comodo.name:
			npc.tomar_susto(tipo_susto, pontos_susto if npc.nivel_medo < nivel_fraco else pontos_susto_fraco)
	clarao = 1.0
	house.camera.tremer(4.0)
	house.pos.chutar(3.0)
	for i in 10:
		soltar_faisca(2.0)
	if primeiro_susto:
		primeiro_susto = false
		Onomatopeia.soltar("BZZZT!", global_position + Vector2(0, -50), AMARELO, 4.0)
	else:
		Onomatopeia.soltar("ZAP!", global_position + Vector2(randf_range(-20.0, 20.0), -44), AMARELO, 3.0)

func luzes_do_comodo() -> Array:
	return get_tree().get_nodes_in_group("luz").filter(func(luz): return GameManager.house.comodo_em(luz.global_position) == comodo.name)

func soltar_faisca(forca: float) -> void:
	var direcao = Vector2.from_angle(randf_range(-PI, 0.0))
	faiscas.append([Vector2(randf_range(-6.0, 6.0), randf_range(-8.0, 8.0)), direcao * randf_range(60.0, 160.0) * forca, randf_range(0.6, 1.0)])

func _draw() -> void:
	# o cômodo apagado, por cima de quem está lá (os medidores ficam acima, então brilham no escuro).
	# o relâmpago acende tudo de uma vez: some o escuro e passa um branco rápido
	var onde = Rect2(to_local(area.position), area.size)
	if escuro > 0.01:
		draw_texture_rect(sombra, onde, false, Color(0.02, 0.0, 0.06, escuro * (1.0 - clarao) * 0.85))
	if clarao > 0.01:
		draw_texture_rect(sombra, onde, false, Color(1, 1, 1, clarao * clarao * 0.35))

	for f in faiscas:
		draw_line(f[0], f[0] - f[1] * 0.04, Color(1, 0.95, 0.6, f[2]), 2.0)

	# a placa amarela, que treme segurando e afunda no clique
	var carga = minf(tempo / tempo_carga, 1.0) if segurando else 0.0
	var tremida = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).round() * 2.0 * carga
	var tamanho = TAMANHO * (1.0 + 0.15 * realce) * Vector2(1.0 + 0.2 * amasso, 1.0 - 0.2 * amasso)
	var placa = Rect2(-tamanho / 2.0 + tremida, tamanho)
	if realce > 0.01:
		draw_rect(placa.grow(5.0), Color(1, 1, 1, realce * 0.9), false, 2.0)
	draw_rect(placa.grow(2.0), Color.BLACK)
	draw_rect(placa, AMARELO.lerp(Color.WHITE, 0.4 * clarao))
	# a alavanca: em cima desligada, embaixo segurando
	var alavanca = Vector2(tamanho.x * 0.35, tamanho.y * 0.4)
	var y = placa.position.y + (tamanho.y * 0.52 if segurando else tamanho.y * 0.08)
	draw_rect(Rect2(Vector2(placa.get_center().x - alavanca.x / 2.0, y), alavanca), Color(0.3, 0.22, 0.05))

# som de placeholder: amostras de onda(t) em 16 bits
static func gerar_som(duracao: float, onda: Callable, repetir: bool = false) -> AudioStreamWAV:
	var taxa = 22050
	var amostras = int(duracao * taxa)
	var dados = PackedByteArray()
	dados.resize(amostras * 2)
	for i in amostras:
		dados.encode_s16(i * 2, int(clampf(onda.call(i / float(taxa)), -1.0, 1.0) * 32767.0))
	var som = AudioStreamWAV.new()
	som.format = AudioStreamWAV.FORMAT_16_BITS
	som.mix_rate = taxa
	som.data = dados
	if repetir:
		som.loop_mode = AudioStreamWAV.LOOP_FORWARD
		som.loop_end = amostras
	return som
