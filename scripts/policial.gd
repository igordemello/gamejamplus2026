extends Inimigo

# Prisão: vai até o fantasma solto mais perto, apita e joga a corrente (o ímã do jogador, em cinza):
# o fantasma fica parado, cinza e sem ações por tempo_prisao segundos

const MARCA = preload("res://scripts/marca_atracao.gd")

@export var tempo_prisao: float = 20.0

var sirene: PointLight2D

func _ready() -> void:
	add_to_group("policial")
	super()
	cor_sprite = Color(0.55, 0.7, 1.3)
	sprite.self_modulate = cor_sprite
	# a sirene na cabeça, piscando vermelho e azul
	sirene = PointLight2D.new()
	sirene.texture = preload("res://assets/luz.tres")
	sirene.texture_scale = 1.3
	sirene.energy = 1.4
	sirene.position = Vector2(0, -104)
	add_child(sirene)

func _process(delta: float) -> void:
	super(delta)
	sirene.color = Color(1, 0.15, 0.15) if fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.3 else Color(0.2, 0.4, 1)
	sirene.energy = 1.4 * alfa

# algema
func icone() -> Array:
	return [
		".##...##.",
		"#..#.#..#",
		"#..###..#",
		"#..#.#..#",
		".##...##.",
	]

func procurar_alvo() -> Node2D:
	return fantasma_mais_perto()

func alvo_valido(quem: Node2D) -> bool:
	return fantasma_livre(quem) and not quem.preso()

func preparar() -> void:
	Onomatopeia.soltar("PIIII!", global_position + Vector2(18, -200), Color(0.85, 0.92, 1.0), 4.0)
	house.camera.tremer(2.0)

func usar(fantasma: Node2D) -> bool:
	fantasma.prender(tempo_prisao)
	var meio = centro_de(fantasma)
	var marca = MARCA.new()
	marca.alvo = fantasma
	marca.origem = mao()
	# o círculo fica no chão embaixo dele (tem fantasma com a origem no meio do desenho)
	marca.lugar = Vector2(meio.x, maxf(fantasma.global_position.y, meio.y + 40.0))
	# encostado numa parede de baixo, esse ponto cai nela: sobe pro chão
	if house.eh_parede(marca.lugar):
		marca.lugar = house.ponto_na_casa(marca.lugar)
	marca.cor = MARCA.COR_CORRENTE
	marca.duracao = tempo_prisao
	house.efeitos_chao.add_child(marca)
	GameManager.som.tocar("cavaleiro")
	GameManager.hitstop(0.08)
	house.camera.tremer(5.0)
	house.camera.chutar(0.03)
	house.pos.chutar(3.5)
	return true

func som_de_chegada() -> void:
	GameManager.som.tocar("sirene", 6.0, 2.5)
