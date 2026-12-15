extends Inimigo

# Capturar: vai até o fantasma solto mais perto, carrega o aparelho e suga ele com um raio: o fantasma
# fica branco tremendo, é puxado girando e encolhendo e some lá dentro. não volta

# segura o fantasma no raio antes de puxar, e o tempo da puxada
@export var tempo_segura: float = 0.45
@export var tempo_puxa: float = 0.7

var capturado: Node2D
# de onde sai o raio: a mão na hora do golpe
var boca: Vector2
var proximo_rastro: float = 0.0
# estouro na mão quando engole (1 e cai) e as faíscas dele: [posição, velocidade, vida]
var estouro: float = 0.0
var faiscas: Array = []
static var som_carga: AudioStreamWAV
static var som_vwoom: AudioStreamWAV
static var som_bips: AudioStreamWAV

func _ready() -> void:
	super()
	if som_carga == null:
		som_carga = SOM.gerar_som(1.0, onda_carga)
		som_vwoom = SOM.gerar_som(1.3, onda_vwoom)
		som_bips = SOM.gerar_som(0.5, onda_bips)

func _process(delta: float) -> void:
	super(delta)
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	# carregando o aparelho: treme de pixel em pixel
	if current_estado != Estado.Infarta:
		sprite.offset.x = roundf(sin(tempo_fx * 55.0)) if preparando >= 0.0 else 0.0
	if is_instance_valid(capturado):
		proximo_rastro -= real
		if proximo_rastro <= 0.0:
			proximo_rastro = 0.04
			soltar_rastro()
	estouro = move_toward(estouro, 0.0, 2.5 * real)
	for faisca in faiscas:
		faisca[0] += faisca[1] * real
		faisca[1] *= 0.9
		faisca[2] -= real
	faiscas = faiscas.filter(func(faisca): return faisca[2] > 0.0)

# frasco
func icone() -> Array:
	return [
		".#####.",
		"..#.#..",
		"..#.#..",
		".#...#.",
		"#.....#",
		"#######",
		"#######",
	]

func procurar_alvo() -> Node2D:
	return fantasma_mais_perto()

func alvo_valido(quem: Node2D) -> bool:
	return fantasma_livre(quem)

func preparar() -> void:
	tocar_gerado(som_carga, -14.0)

func usar(fantasma: Node2D) -> bool:
	capturado = fantasma
	usando = true
	boca = mao()
	# se o policial tinha prendido, a corrente some quieta (a marca vê que saiu do grupo)
	fantasma.tempo_preso = 0.0
	fantasma.remove_from_group("fantasma")
	fantasma.congelar(true)
	Onomatopeia.soltar("VWOOOMM!", boca + Vector2(0, -150), cor_aura.lerp(Color.WHITE, 0.3), 5.0)
	tocar_gerado(som_vwoom, -8.0)
	GameManager.hitstop(0.06)
	house.camera.tremer(5.0)
	house.camera.chutar(0.04)
	house.pos.chutar(4.0)
	var material: ShaderMaterial = fantasma.material_fantasma
	var escala = fantasma.scale
	# a puxada é do fantasma: termina mesmo se o cientista infartar no meio
	var puxa = fantasma.create_tween()
	puxa.tween_method(func(x): material.set_shader_parameter("brilho", x), 0.0, 0.7, tempo_segura)
	puxa.tween_property(fantasma, "global_position", boca, tempo_puxa).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	puxa.parallel().tween_property(fantasma, "scale", escala * 0.05, tempo_puxa).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	puxa.parallel().tween_property(fantasma, "rotation", TAU * 2.0, tempo_puxa).set_ease(Tween.EASE_IN)
	puxa.parallel().tween_method(func(x): material.set_shader_parameter("brilho", x), 0.7, 1.0, tempo_puxa)
	puxa.tween_callback(engolir)
	return true

# sumiu no aparelho: estouro de luz na mão, tela sente e o letreiro
func engolir() -> void:
	if is_instance_valid(capturado):
		capturado.queue_free()
	capturado = null
	usando = false
	soco = 1.0
	estouro = 1.0
	tranco(1.3)
	for i in 18:
		faiscas.append([boca, Vector2.from_angle(randf() * TAU) * randf_range(120.0, 320.0), randf_range(0.3, 0.7)])
	GameManager.hitstop(0.12)
	house.camera.tremer(8.0)
	house.camera.chutar(0.06)
	house.pos.chutar(6.0)
	house.piscar_luzes(boca, 0.4)
	house.ui.letreiro("CAPTURADO!", get_global_transform_with_canvas() * Vector2(0, -230))
	var som = GameManager.som.tocar("vush")
	if som:
		som.pitch_scale = 0.6

func som_de_chegada() -> void:
	tocar_gerado(som_bips, -12.0)

# cópia clara do fantasma ficando pra trás enquanto ele é puxado
func soltar_rastro() -> void:
	var desenho: AnimatedSprite2D = capturado.get_node("AnimatedSprite2D")
	var copia = Sprite2D.new()
	copia.texture = desenho.sprite_frames.get_frame_texture(desenho.animation, desenho.frame)
	copia.offset = desenho.offset
	copia.flip_h = desenho.flip_h
	copia.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	copia.material = BRILHO
	copia.modulate = Color(cor_aura, 0.45)
	copia.z_index = 1
	house.y_sort.add_child(copia)
	copia.global_transform = desenho.global_transform
	var some = copia.create_tween()
	some.tween_property(copia, "modulate:a", 0.0, 0.25)
	some.tween_callback(copia.queue_free)

# por cima: faíscas entrando no aparelho enquanto carrega, o raio enquanto suga, e o estouro
func _desenhar_acima() -> void:
	super()
	if alfa <= 0.01:
		return
	var mao_aqui = mao() - global_position
	if preparando >= 0.0:
		var carga = clampf(preparando / preparo, 0.0, 1.0)
		for i in 10:
			var fase = fmod(tempo_fx * 2.5 + i / 10.0, 1.0)
			var ponto = mao_aqui + Vector2.from_angle(i * 2.4 + tempo_fx * 3.0) * (1.0 - fase) * 64.0
			acima.draw_rect(Rect2(ponto.round() - Vector2(1.5, 1.5), Vector2(3, 3)), Color(cor_aura, fase * carga))
		acima.draw_circle(mao_aqui, 3.0 + 7.0 * carga + sin(tempo_fx * 40.0) * 1.5, Color(cor_aura, 0.7 * carga))
	if is_instance_valid(capturado):
		desenhar_raio(boca - global_position, centro_de(capturado) - global_position)
	if estouro > 0.0:
		acima.draw_circle(boca - global_position, 26.0 * estouro, Color(Color.WHITE, estouro * 0.8))
		acima.draw_arc(boca - global_position, 10.0 + (1.0 - estouro) * 110.0, 0.0, TAU, 32, Color(cor_aura, estouro), 2.0 + 8.0 * estouro)
	for faisca in faiscas:
		var ponto = (faisca[0] - global_position).round()
		acima.draw_rect(Rect2(ponto - Vector2(2, 2), Vector2(4, 4)), Color(cor_aura.lerp(Color.WHITE, 0.5), clampf(faisca[2] * 3.0, 0.0, 1.0)))

# três fios ondulando em volta de um miolo branco, com bolinhas correndo pro aparelho
func desenhar_raio(de: Vector2, ate: Vector2) -> void:
	var lado = (ate - de).orthogonal().normalized()
	for fio in 3:
		var pontos = PackedVector2Array()
		for i in 21:
			var t = i / 20.0
			var onda = sin(t * PI) * sin(t * 16.0 - tempo_fx * 35.0 + fio * 2.1) * (12.0 - fio * 3.5)
			pontos.append(de.lerp(ate, t) + lado * onda)
		acima.draw_polyline(pontos, Color(cor_aura, 0.5), 4.0 - fio)
	acima.draw_line(de, ate, Color(1, 1, 1, 0.75), 2.0)
	for i in 12:
		var t = fmod(tempo_fx * 1.6 + i / 12.0, 1.0)
		var ponto = ate.lerp(de, t * t) + lado * sin(i * 2.4 + tempo_fx * 6.0) * 14.0 * (1.0 - t)
		acima.draw_rect(Rect2(ponto.round() - Vector2(2, 2), Vector2(4, 4)), Color(cor_aura.lerp(Color.WHITE, 0.4), 0.9))
	acima.draw_circle(de, 7.0 + sin(tempo_fx * 50.0) * 2.0, Color(cor_aura, 0.85))
	acima.draw_circle(ate, 24.0 + sin(tempo_fx * 30.0) * 3.0, Color(cor_aura, 0.15))

# carga subindo, com estalos
static func onda_carga(t: float) -> float:
	var k = log(1400.0 / 180.0)
	var fase = TAU * 180.0 * (exp(k * t) - 1.0) / k
	var estalo = (randf() * 2.0 - 1.0) if randf() < 0.02 else 0.0
	return (sin(fase) * 0.35 + estalo * 0.5) * minf(t / 0.6, 1.0) * clampf((1.0 - t) / 0.05, 0.0, 1.0)

# o VWOOOMM: grave descendo, ondulando, com chiado de sucção
static func onda_vwoom(t: float) -> float:
	var k = log(70.0 / 420.0)
	var fase = TAU * 420.0 * (exp(k * t / 1.3) - 1.0) / (k / 1.3)
	var corpo = sin(fase) + 0.5 * sin(2.0 * fase) + 0.25 * sin(3.0 * fase)
	var volume = minf(t / 0.03, 1.0) * clampf((1.3 - t) / 0.4, 0.0, 1.0) * (0.75 + 0.25 * sin(TAU * 9.0 * t))
	return (corpo * 0.3 + (randf() * 2.0 - 1.0) * 0.12) * volume

# bip bip biiip
static func onda_bips(t: float) -> float:
	var f = 1750.0 if t > 0.3 else 1300.0
	var ligado = 1.0 if fmod(t, 0.15) < 0.08 or t > 0.3 else 0.0
	return signf(sin(TAU * f * t)) * 0.18 * ligado * clampf((0.5 - t) / 0.05, 0.0, 1.0)
