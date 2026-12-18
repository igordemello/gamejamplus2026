extends Node2D

# uma moeda voando na interface (coordenadas de tela). pula de onde saiu girando, voa em curva até o destino
# deixando rastro, e ao chegar estoura num anel com faíscas. o ui_main cria uma por moeda ganha ou gasta.
# tudo em tempo real: no hitstop e na câmera lenta ela continua voando

var textura: Texture2D
var de: Vector2
var ate: Vector2
# se tiver, o destino é o meio dele (o saldo anda quando o número do lado muda de largura)
var alvo: Control
# espera antes de aparecer (várias moedas saem uma atrás da outra)
var atraso: float = 0.0
# altura do pulo antes de voar e pra que lado ele vai
var pulo: float = 90.0
var lado: float = 0.0
var duracao_voo: float = 0.55
# tamanho na tela: no alto do pulo e chegando
var lado_pulo: float = 44.0
var lado_chegada: float = 40.0
# rastro e faíscas
var cor: Color = Color.WHITE
var ao_chegar: Callable
# o endless exagera: anel maior, mais faíscas, rastro mais comprido e um halo na cor em volta da moeda
var escala_estouro: float = 1.0
var n_faiscas: int = 10
var tam_rastro: int = 8
var brilho: float = 0.0
# força do anel e das faíscas na chegada: no endless só a última moeda de uma leva estoura forte
# (chegando em sequência, os anéis grossos se somavam num disco em cima do ícone do saldo)
var anel: float = 1.0

const DURACAO_PULO = 0.32
const DURACAO_ESTOURO = 0.4

var t: float = 0.0
var giro: float = randf() * TAU
var rastro: Array[Vector2] = []
# {pos, vel}
var faiscas: Array = []
var chegou: bool = false
var pos: Vector2
var lado_agora: float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pos = de

func _process(delta: float) -> void:
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	t += real
	var u = t - atraso
	if u < 0.0:
		return
	if is_instance_valid(alvo) and not chegou:
		ate = alvo.get_global_rect().get_center()
	var alto = de + Vector2(lado, -pulo)
	if u < DURACAO_PULO:
		# sai pulando e crescendo (com um pouquinho de passada)
		var p = u / DURACAO_PULO
		pos = de.lerp(alto, 1.0 - (1.0 - p) * (1.0 - p))
		lado_agora = lado_pulo * minf(p * 1.6, 1.0) * (1.0 + 0.25 * sin(p * PI))
		giro += real * 10.0
	elif u < DURACAO_PULO + duracao_voo:
		# curva: sobe mais um pouco e mergulha no destino, acelerando
		var p = (u - DURACAO_PULO) / duracao_voo
		p *= p
		var meio = alto + Vector2(0.0, -80.0)
		pos = alto.lerp(meio, p).lerp(meio.lerp(ate, p), p)
		lado_agora = lerpf(lado_pulo, lado_chegada, p)
		giro += real * 18.0
		rastro.append(pos)
		if rastro.size() > tam_rastro:
			rastro.remove_at(0)
	elif not chegou:
		chegou = true
		pos = ate
		rastro.clear()
		for i in n_faiscas:
			var direcao = Vector2.from_angle(TAU * i / float(n_faiscas) + randf() * 0.5)
			faiscas.append({"pos": ate + direcao * 8.0, "vel": direcao * randf_range(160.0, 320.0) * sqrt(escala_estouro)})
		if ao_chegar.is_valid():
			ao_chegar.call()
	else:
		for f in faiscas:
			f.vel *= 1.0 - minf(real * 7.0, 1.0)
			f.pos += f.vel * real
		if u > DURACAO_PULO + duracao_voo + DURACAO_ESTOURO:
			queue_free()
	queue_redraw()

func _draw() -> void:
	var u = t - atraso
	if u < 0.0:
		return
	if chegou:
		# anel abrindo e faíscas quadradas
		var k = clampf((u - DURACAO_PULO - duracao_voo) / DURACAO_ESTOURO, 0.0, 1.0)
		# com brilho (endless) o anel fica mais grosso
		draw_arc(ate, (10.0 + 34.0 * k) * escala_estouro, 0.0, TAU, 32, Color(cor, (1.0 - k) * anel), (4.0 * (1.0 - k) + 1.0) * (1.0 + brilho * anel), true)
		for f in faiscas:
			draw_rect(Rect2(f.pos - Vector2(3, 3), Vector2(6, 6)), Color(cor, (1.0 - k) * maxf(anel, 0.5)))
		return
	# rastro e halo somem chegando: as moedas convergem no mesmo ponto e se somavam numa bola em cima do saldo
	var longe = clampf(pos.distance_to(ate) / 140.0, 0.0, 1.0) if brilho > 0.0 else 1.0
	for i in rastro.size():
		var k = (i + 1.0) / rastro.size()
		draw_circle(rastro[i], lado_agora * 0.22 * k, Color(cor, 0.5 * k * longe), true, -1.0, true)
	if brilho > 0.0:
		draw_circle(pos, lado_agora * 0.75, Color(cor, 0.22 * brilho * longe), true, -1.0, true)
	# girando: a largura vai e volta e de lado ela escurece (parece de verdade)
	var face = absf(cos(giro))
	draw_set_transform(pos, 0.0, Vector2(maxf(face, 0.12), 1.0))
	var tam = Vector2.ONE * lado_agora
	draw_texture_rect(textura, Rect2(-tam / 2.0, tam), false, Color(0.55, 0.55, 0.55).lerp(Color.WHITE, face))
