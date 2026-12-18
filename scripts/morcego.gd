extends Fantasma

const SEM_LUZ = preload("res://assets/sem_luz.tres")

@export var velocidade: float = 120.0
@export var raio_colisao: float = 20.0

@export var medo_bater_asas: int = 24
@export var forca_empurrao: float = 250.0
# todo mundo nesse raio em volta dele se assusta e é empurrado pra longe
@export var raio_bater_asas: float = 150.0

# mordida sanguinária: gruda em quem está bem perto e suga até morrer. o medo total sai em goles
@export var raio_mordida: float = 80.0
@export var medo_mordida: int = 45
@export var goles: int = 5
@export var tempo_gole: float = 0.6

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var mordendo: bool = false
var vitima: Npc
var goles_dados: int = 0
var proximo_gole: float = 0.0
# gotas de sangue caindo do pescoço: [posição no mundo, velocidade, vida]
var gotas: Array = []

var direcao: Vector2 = Vector2.from_angle(randf() * TAU)
# onde ele estava há pouco: sem sair de perto daqui, procura um caminho aberto
var ancora: Vector2 = Vector2.INF
var tempo_ancora: float = 0.0
# o último lugar sem parede: encostou em parede, volta pra cá. a casa é toda cercada, então não tem como sair
var ultimo_bom: Vector2 = Vector2.INF

func _ready() -> void:
	# só as gotas, desenhadas por ele mesmo; o sprite tem o material próprio
	material = SEM_LUZ
	for acao in acoes:
		if acao.metodo == &"direcionar_voo":
			acao.icone = icone_mover()

func _process(delta: float) -> void:
	super(delta)
	for gota in gotas:
		gota[1].y += 500.0 * delta
		gota[0] += gota[1] * delta
		gota[2] -= delta
	gotas = gotas.filter(func(g): return g[2] > 0.0)
	queue_redraw()

func _draw() -> void:
	for gota in gotas:
		draw_rect(Rect2(to_local(gota[0]).round() - Vector2(2, 2), Vector2(4, 4)), Color(0.8, 0.1, 0.1, minf(gota[2] * 3.0, 1.0)))

func _physics_process(delta: float) -> void:
	if mordendo:
		sugar(delta)
		return
	# um inimigo vindo pegar ele: para no ar
	if esperando > 0.0:
		return
	var house = GameManager.house
	var passo = direcao * velocidade * delta

	# se por algum motivo entrou numa parede, segue reto até sair; quicar ali dentro prende ele
	if house.eh_parede(global_position):
		global_position = ultimo_bom if ultimo_bom != Vector2.INF else house.ponto_na_casa(global_position)
		direcao = direcao_livre()
		return
	ultimo_bom = global_position

	var frente = direcao.sign() * raio_colisao

	var bateu_x = parede_adiante(Vector2(passo.x + frente.x, 0))
	var bateu_y = parede_adiante(Vector2(0, passo.y + frente.y))
	# quina de parede pega na diagonal
	if not bateu_x and not bateu_y and parede_adiante(passo + frente):
		bateu_x = true
		bateu_y = true

	if bateu_x:
		direcao.x = -direcao.x
	if bateu_y:
		direcao.y = -direcao.y
	# quica um pouco torto: reto, ele ficava indo e voltando entre duas paredes pra sempre
	if bateu_x or bateu_y:
		direcao = direcao.rotated(randf_range(-0.5, 0.5))

	global_position += direcao * velocidade * delta

	tempo_ancora += delta
	if ancora == Vector2.INF:
		ancora = global_position
	if tempo_ancora >= 3.0:
		if global_position.distance_to(ancora) < 150.0:
			direcao = direcao_livre()
		ancora = global_position
		tempo_ancora = 0.0

func redirecionar() -> bool:
	direcao = direcao_livre()
	return true

# a direção com mais espaço aberto pela frente (entre as melhores, uma sorteada)
func direcao_livre() -> Vector2:
	var opcoes = []
	for i in 16:
		var dir = Vector2.from_angle(TAU * i / 16.0)
		var livre = 0.0
		while livre < 700.0 and not GameManager.house.eh_parede(global_position + dir * (livre + 24.0)):
			livre += 24.0
		opcoes.append([livre, dir])
	opcoes.sort_custom(func(a, b): return a[0] > b[0])
	return opcoes.slice(0, 3).pick_random()[1]

# olha o caminho todo até lá, não só a ponta: parede fina (menor que o raio de colisão) não deixa ele passar
func parede_adiante(desvio: Vector2) -> bool:
	for i in range(1, 5):
		if GameManager.house.eh_parede(global_position + desvio * (i / 4.0)):
			return true
	return false

func area_de(acao: Acao) -> Dictionary:
	if acao.metodo == &"direcionar_voo":
		return {}
	return area_raio(raio_mordida if acao.metodo == &"mordida_sanguinaria" else raio_bater_asas)

func mira_valida(acao: Acao, onde: Vector2) -> bool:
	if acao.metodo == &"direcionar_voo":
		return not mordendo and global_position.distance_to(onde) > 8.0
	return super(acao, onde)

func direcionar_voo(onde: Vector2) -> bool:
	if mordendo or global_position.distance_to(onde) <= 8.0:
		return false
	direcao = global_position.direction_to(onde)
	ancora = global_position
	tempo_ancora = 0.0
	return true

func ocupado() -> bool:
	return mordendo

# gruda no pescoço de quem estiver colado nele e suga até acabar; depois morre
func mordida_sanguinaria() -> bool:
	if mordendo:
		return false
	var alvo: Npc = null
	for npc in get_tree().get_nodes_in_group("npc"):
		var distancia = global_position.distance_to(npc.global_position)
		if distancia <= raio_mordida and ve(npc.global_position) and (alvo == null or distancia < global_position.distance_to(alvo.global_position)):
			alvo = npc
	if alvo == null:
		onomatopeia("LONGE DEMAIS!", Color(1, 0.45, 0.45))
		return false

	mordendo = true
	vitima = alvo
	goles_dados = 0
	proximo_gole = 0.25
	# na frente da pessoa, batendo as asas rápido e com a luz vermelha
	z_index = 1
	sprite.speed_scale = 2.0
	luz.color = Color(1, 0.25, 0.2)
	vitima.atordoar(proximo_gole + goles * tempo_gole)
	onomatopeia("NHAC!", Color(0.9, 0.2, 0.2))
	var som = GameManager.som.tocar("caveira_mordida")
	if som:
		som.pitch_scale = 1.5
	GameManager.house.camera.tremer(3.0)
	return true

func sugar(delta: float) -> void:
	# a vítima infartou no meio: acabou o jantar
	if not is_instance_valid(vitima) or not vitima.is_in_group("npc"):
		morrer()
		return
	var lado = -1.0 if vitima.sprite.flip_h else 1.0
	var pescoco = vitima.global_position + Vector2(10.0 * lado, vitima.topo_desenho * 0.72)
	global_position = global_position.lerp(pescoco, minf(18.0 * delta, 1.0))
	proximo_gole -= delta
	if proximo_gole > 0.0:
		return
	if goles_dados == goles:
		morrer()
		return
	proximo_gole = tempo_gole
	goles_dados += 1
	# cada gole com um nome: a repetição pesa entre mordidas, não entre os goles da mesma
	vitima.tomar_susto("mordida%d" % goles_dados, roundi(float(medo_mordida) / goles), self)
	pulinho()
	for i in 3:
		gotas.append([pescoco + Vector2(randf_range(-4, 4), 0), Vector2(randf_range(-40, 40), randf_range(-70, -10)), randf_range(0.4, 0.7)])

# estufado de sangue: para de bater as asas, cai e some numa fumaça
func morrer() -> void:
	mordendo = false
	vitima = null
	remove_from_group("fantasma")
	set_physics_process(false)
	if tween_pulinho:
		tween_pulinho.kill()
	if escala_sprite != Vector2.ZERO:
		sprite.scale = escala_sprite
	sprite.speed_scale = 1.0
	onomatopeia("BURP!", Color(0.9, 0.2, 0.2))
	var tween = create_tween()
	tween.tween_property(sprite, "scale", sprite.scale * 1.35, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(sprite.stop)
	tween.tween_property(self, "global_position:y", global_position.y + 40.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(sprite, "rotation", PI, 0.35)
	tween.tween_callback(func():
		var fumaca = FUMACA.instantiate()
		fumaca.position = get_parent().to_local(global_position)
		get_parent().add_child(fumaca)
		GameManager.house.camera.tremer(2.0))
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)

func bater_asas() -> bool:
	onomatopeia("FLAP FLAP", Color(0.75, 0.6, 1))
	GameManager.som.tocar("morcego")
	# duas piscadas brancas, cada uma do tamanho de um quadro do voo
	piscar(2, 1.0 / sprite.sprite_frames.get_animation_speed(sprite.animation))

	var perto = get_tree().get_nodes_in_group("npc").filter(func(npc): return global_position.distance_to(npc.global_position) <= raio_bater_asas and ve(npc.global_position))
	var medo = medo_em_grupo(medo_bater_asas, perto.size())
	sentir_grupo(perto)
	for npc in perto:
		npc.velocity += global_position.direction_to(npc.global_position) * forca_empurrao
		npc.tomar_susto("morcego", medo, self)

	return true
