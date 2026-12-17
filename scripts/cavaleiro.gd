extends Fantasma

@export var raio_espada: float = 150.0
@export var medo_espada: int = 30
@export var tempo_fuga: float = 3.0

# levitação: as peças sobem assustando quem está no raio, e depois todo susto nesse raio vale mais (a House lê isso)
@export var raio_levitacao: float = 220.0
@export var medo_levitacao: int = 20
@export var intensidade_levitacao: float = 2.0
@export var duracao_levitacao: float = 30.0

# quanto cada peça sobe e abre (em pixels da arte) e quanto gira balançando
const SUBIDA = {"pernas": Vector2(0, -2), "ombro_esq": Vector2(-4, -7), "ombro_dir": Vector2(4, -7), "peito": Vector2(0, -5), "elmo": Vector2(0, -10), "espada": Vector2(0, -16)}
const GIRO = {"pernas": 0.03, "ombro_esq": 0.12, "ombro_dir": 0.12, "peito": 0.04, "elmo": 0.08, "espada": 0.15}

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
# as peças recortadas da estátua, filhas do sprite (escondidas com ela montada)
@onready var pecas: Array[Node] = sprite.get_children()

var lugar_peca: Array[Vector2] = []
var tempo_levitacao: float = 0.0
# 0 = montada, 1 = lá em cima
var subida: float = 0.0
# antes de subir, tudo treme no lugar
var rateando: bool = false
var tempo: float = 0.0
# golpe de espada com ela solta: a espada voa na pessoa e volta girando
var investida: Vector2 = Vector2.ZERO
var giro_espada: float = 0.0
# um susto dobrado no raio: a armadura chacoalha (1 a 0)
var chacoalho: float = 0.0

func _ready() -> void:
	sprite.animation_finished.connect(sprite.play.bind("parada"))
	for peca in pecas:
		lugar_peca.append(peca.position)

func _process(delta: float) -> void:
	super(delta)
	if not levitando():
		return
	tempo += delta
	if tempo_levitacao > 0.0:
		tempo_levitacao -= delta
		if tempo_levitacao <= 0.0:
			cair()
	luz.energy += 0.5 * subida
	chacoalho = maxf(chacoalho - 2.5 * delta, 0.0)
	for i in pecas.size():
		var peca = pecas[i]
		var fase = i * 1.7
		# lá em cima cada peça treme sozinha de vez em quando
		var tremor = 1.0 if rateando else maxf(pow(maxf(sin(tempo * 0.8 + fase * 2.0), 0.0), 12.0), chacoalho * 2.0)
		var desvio = SUBIDA[peca.name] * subida + Vector2(sin(tempo * 47.0 + fase * 5.0) * tremor, sin(tempo * 2.2 + fase) * 2.0 * subida)
		if peca.name == "espada":
			desvio += investida
		peca.position = lugar_peca[i] + desvio.round()
		peca.rotation = sin(tempo * 1.4 + fase) * GIRO[peca.name] * subida + (giro_espada if peca.name == "espada" else 0.0)

func levitando() -> bool:
	return pecas[0].visible

func area_de(acao: Acao) -> Dictionary:
	return area_raio(raio_levitacao if acao.metodo == &"levitacao" else raio_espada)

# a estátua ataca quem estiver passando mais perto dela
func susto_de_espada() -> bool:
	var alvo: Npc = null
	for npc in get_tree().get_nodes_in_group("npc"):
		var distancia = global_position.distance_to(npc.global_position)
		if distancia <= raio_espada and ve(npc.global_position) and (alvo == null or distancia < global_position.distance_to(alvo.global_position)):
			alvo = npc
	if alvo == null:
		return false

	if levitando():
		golpe_solto(global_position.direction_to(alvo.global_position))
	else:
		sprite.play("atacar")
	onomatopeia("SHING!", Color(0.8, 0.9, 1))
	GameManager.som.tocar("cavaleiro")
	alvo.tomar_susto("espada", medo_espada, self)
	# quem levou a espadada sai de perto
	alvo.correr_para_outro_comodo(tempo_fuga)
	return true

func golpe_solto(direcao: Vector2) -> void:
	var tween = create_tween()
	tween.tween_property(self, "investida", direcao * 24.0, 0.1).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "giro_espada", TAU, 0.35)
	tween.tween_property(self, "investida", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): giro_espada = 0.0)

# a armadura se desmonta: treme no lugar, as peças sobem e ficam flutuando
func levitacao() -> bool:
	if levitando():
		return false
	tempo_levitacao = duracao_levitacao
	tempo = 0.0
	rateando = true
	sprite.play("base")
	for peca in pecas:
		peca.show()
	onomatopeia("CLANG CLANG", Color(0.6, 1, 0.75))
	var som = GameManager.som.tocar("cavaleiro")
	if som:
		som.pitch_scale = 0.5
	GameManager.house.camera.tremer(2.0)
	var tween = create_tween()
	tween.tween_interval(0.6)
	tween.tween_callback(subir)
	tween.tween_property(self, "subida", 1.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return true

# as peças sobem: assusta quem está no raio e só aí o x2 começa (esse susto não é dobrado)
func subir() -> void:
	rateando = false
	var perto = get_tree().get_nodes_in_group("npc").filter(func(npc): return global_position.distance_to(npc.global_position) <= raio_levitacao and ve(npc.global_position))
	var medo = medo_em_grupo(medo_levitacao, perto.size())
	sentir_grupo(perto)
	for npc in perto:
		npc.tomar_susto("levitacao", medo, self)
	onomatopeia("BUUU!", Color(0.6, 1, 0.75))
	GameManager.house.camera.tremer(4.0)
	add_to_group("levitacao")

# um susto pegou alguém no raio e saiu dobrado: a pessoa pisca verde com "X2!" e a armadura chacoalha
func reforcar(npc: Npc) -> void:
	npc.sprite.modulate = Color(1.3, 2.2, 1.5)
	Onomatopeia.soltar("X%s!" % str(intensidade_levitacao).trim_suffix(".0"), npc.global_position + Vector2(randf_range(-20.0, 20.0), -150.0), Color(0.6, 1, 0.75), 2.5)
	chacoalho = 1.0

func cair() -> void:
	remove_from_group("levitacao")
	var tween = create_tween()
	tween.tween_property(self, "subida", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(pousar)

# as peças se encaixam de volta com um clank
func pousar() -> void:
	for peca in pecas:
		peca.hide()
	sprite.play("parada")
	onomatopeia("CLANK!", Color(0.8, 0.9, 1))
	var som = GameManager.som.tocar("caveira_pow")
	if som:
		som.pitch_scale = 0.7
	GameManager.house.camera.tremer(4.0)
	pulinho()
