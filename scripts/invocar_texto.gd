extends Control

# o texto do pai (o Jogar do hub) se forma de faíscas: elas vêm de todo lado girando, se juntam nas letras
# e as letras aparecem em blocos, com a beirada em brasa (o contrário de desintegrar).
# o pai precisa do material com assets/invocar.gdshader. invocar() começa; no fim emite pronto

signal pronto

@export var duracao: float = 1.6
@export var quantas: int = 200
# de quão longe as faíscas vêm (px)
@export var distancia: float = 600.0
# quanto elas giram no caminho (px pro lado, no meio do caminho)
@export var curva: float = 160.0

const CORES = [Color(1.0, 0.95, 0.8), Color(1.0, 0.6, 0.25), Color(1.0, 0.25, 0.12)]

# 0 a 1: quanto do texto já apareceu (o hub usa pro halo e pra sombra)
var progresso: float = 1.0
var tempo: float = 0.0
var faiscas: Array = []

func _ready() -> void:
	set_process(false)

func invocar() -> void:
	tempo = 0.0
	faiscas.clear()
	var area = area_do_texto()
	for i in quantas:
		var ate = area.position + Vector2(randf(), randf()) * area.size
		# cada uma chega num momento, junto com as letras aparecendo
		var chegada = randf_range(0.25, 0.9) * duracao
		faiscas.append({
			"de": ate + Vector2.from_angle(randf() * TAU) * distancia * randf_range(0.5, 1.0),
			"ate": ate,
			"saida": maxf(0.0, chegada - randf_range(0.35, 0.7)),
			"chegada": chegada,
			"giro": curva * randf_range(-1.0, 1.0),
			"cor": CORES.pick_random(),
			"lado": randi_range(2, 4) * 3.0,
		})
	mostrar(0.0)
	set_process(true)

func _process(delta: float) -> void:
	tempo += delta
	# as letras aparecem do 20% ao 95% do tempo
	mostrar(clampf((tempo - duracao * 0.2) / (duracao * 0.75), 0.0, 1.0))
	queue_redraw()
	if tempo >= duracao:
		set_process(false)
		faiscas.clear()
		mostrar(1.0)
		pronto.emit()

func mostrar(quanto: float) -> void:
	progresso = quanto
	get_parent().material.set_shader_parameter("progresso", quanto)

# onde ficam as letras no pai: a largura do texto e a altura das maiúsculas, centralizado como o Button põe
func area_do_texto() -> Rect2:
	var pai: Control = get_parent()
	var fonte = pai.get_theme_font("font")
	var tamanho = pai.get_theme_font_size("font_size")
	var largura = fonte.get_string_size(pai.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	var ascent = fonte.get_ascent(tamanho)
	var base = (pai.size.y - ascent - fonte.get_descent(tamanho)) / 2.0 + ascent
	var altura = ascent * 0.7
	return Rect2((pai.size.x - largura) / 2.0, base - altura, largura, altura)

# onde a faísca está (k de 0 a 1): acelera chegando, girando pro lado no caminho
func caminho(f: Dictionary, k: float) -> Vector2:
	var e = k * k
	return f.de.lerp(f.ate, e) + (f.ate - f.de).orthogonal().normalized() * f.giro * sin(e * PI)

func _draw() -> void:
	for f in faiscas:
		var k = (tempo - f.saida) / (f.chegada - f.saida)
		if k < 0.0:
			continue
		if k < 1.0:
			# com um rastro de quadradinhos menores atrás
			for r in 3:
				var kr = k - r * 0.06
				if kr < 0.0:
					break
				var lado = f.lado * (1.0 - r * 0.25)
				draw_rect(Rect2((caminho(f, kr) - Vector2.ONE * lado / 2.0).round(), Vector2.ONE * lado), Color(f.cor, minf(kr * 4.0, 1.0) * (1.0 - r * 0.35)))
		else:
			# chegou: um estalo que cresce e some
			var d = (tempo - f.chegada) / 0.15
			if d < 1.0:
				var lado = f.lado * (1.0 + d * 1.5)
				draw_rect(Rect2((f.ate - Vector2.ONE * lado / 2.0).round(), Vector2.ONE * lado), Color(1.0, 0.9, 0.7, 1.0 - d))
