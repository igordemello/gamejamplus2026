extends Fantasma

# Ponta da língua no quadro 6 da folha de 64x64, relativa ao centro do sprite.
const PONTA_LINGUA = Vector2(-21.0, -8.0)

@export var velocidade: float = 200.0

@export var medo_comida: int = 50
@export var cena_comida: PackedScene
# até onde ela consegue jogar a comida
@export var alcance_comida: float = 400.0

@export var medo_lambida: int = 42
# distância do centro do NPC até o lado da cara em que a língua encosta
@export var distancia_rosto_lambida: float = 10.0
# quadro em que a língua encosta pela última vez
@export var quadro_lambida: int = 17

@export var amplitude_balanco: float = 1.0
@export var velocidade_balanco: float = 14.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var alvo: Npc
var lado_lambida: float = 0.0
var tempo_balanco: float = 0.0
# onde a comida vai cair
var destino_comida: Vector2

func _ready() -> void:
	sprite.animation_finished.connect(_on_animacao_acabou)
	sprite.frame_changed.connect(_on_quadro_mudou)

func _physics_process(delta: float) -> void:
	# balança de um ladinho pro outro, em pixels inteiros da arte
	tempo_balanco += delta
	if sprite.animation == &"lambida":
		if is_instance_valid(alvo):
			alinhar_lingua()
	else:
		sprite.position.x = roundf(sin(tempo_balanco * velocidade_balanco) * amplitude_balanco)
		if sprite.animation == &"parada" and is_instance_valid(alvo):
			ir_ate_alvo(delta)
		else:
			sprite.position.y = move_toward(sprite.position.y, 0.0, velocidade * delta)
	luz.position = sprite.position

func ocupada() -> bool:
	return sprite.animation != &"parada" or is_instance_valid(alvo)

func area_de(acao: Acao) -> Dictionary:
	return area_raio(alcance_comida) if acao.mira else area_comodo()

func mira_valida(_acao: Acao, onde: Vector2) -> bool:
	return global_position.distance_to(onde) <= alcance_comida and not GameManager.house.eh_parede(onde) and ve(onde)

func comer_e_regorfar(onde: Vector2) -> bool:
	if ocupada():
		return false
	destino_comida = onde
	sprite.flip_h = onde.x > global_position.x
	sprite.play("parindo")
	onomatopeia("NHAC!", Color(0.8, 0.5, 1))
	GameManager.som.tocar("geleia_nhac")
	return true

func lambidao() -> bool:
	if ocupada():
		return false
	alvo = npc_mais_perto()
	lado_lambida = 0.0
	return alvo != null

# Procura uma posição lateral livre na malha, primeiro pelo lado mais próximo.
func lugar_lambida() -> Vector2:
	var house = GameManager.house
	var centro = alvo.global_position
	var distancia = distancia_rosto_lambida + absf(PONTA_LINGUA.x) * sprite.global_scale.x
	if lado_lambida == 0.0:
		lado_lambida = 1.0 if global_position.x >= centro.x else -1.0
	for lado in [lado_lambida, -lado_lambida]:
		for desvio_y in [4.0, 0.0, -4.0]:
			var ponto = centro + Vector2(distancia * lado, desvio_y)
			if house.ponto_na_casa(ponto).distance_to(ponto) <= 1.0 and cabe_em(ponto) and house.comodo_em(ponto) == house.comodo_em(centro) and ve(centro, ponto):
				lado_lambida = lado
				return ponto
	return Vector2.INF

# O ponto de navegação fica ao lado dos pés; o desenho sobe para alcançar o rosto.
func altura_lambida() -> float:
	var rosto_y = alvo.global_position.y + alvo.topo_desenho * 0.68
	return (rosto_y - global_position.y - PONTA_LINGUA.y * sprite.global_scale.y) / global_scale.y

# Mantém o contato mesmo se o sprite aumentar um pouco com o pulinho ou o hover.
func alinhar_lingua() -> void:
	var rosto_x = alvo.global_position.x + distancia_rosto_lambida * lado_lambida
	sprite.position.x = (rosto_x - global_position.x - PONTA_LINGUA.x * lado_lambida * sprite.global_scale.x) / global_scale.x
	sprite.position.y = altura_lambida()

func ir_ate_alvo(delta: float) -> void:
	var house = GameManager.house
	# saiu do cômodo: vai atrás de outro; sem ninguém, não lambeu e a recarga não conta
	if not alvo.is_in_group("npc") or house.comodo_em(alvo.global_position) != house.comodo_em(global_position):
		alvo = npc_mais_perto()
		lado_lambida = 0.0
		if alvo == null:
			liberar_recarga(&"lambidao")
		return

	var destino = lugar_lambida()
	if destino == Vector2.INF:
		alvo = null
		liberar_recarga(&"lambidao")
		return
	var distancia = global_position.distance_to(destino)
	sprite.flip_h = lado_lambida < 0.0
	# Vai subindo conforme se aproxima, para a língua chegar à altura da cara.
	var altura = altura_lambida() * clampf(1.0 - distancia / 60.0, 0.0, 1.0)
	sprite.position.y = move_toward(sprite.position.y, altura, velocidade * delta)
	if distancia <= 2.0:
		lamber()
		return

	andar_pelo_caminho(destino, velocidade * delta)

func lamber() -> void:
	alinhar_lingua()
	# Mostra a língua por cima da vítima mesmo quando a navegação exige parar ligeiramente atrás.
	sprite.z_index = 1
	alvo.sair_do_ponto()
	alvo.sprite.flip_h = global_position.x < alvo.global_position.x
	sprite.play("lambida")
	onomatopeia("SLURP!", Color(1, 0.5, 0.8))
	# segura a pessoa até a última lambida, quando ela leva o susto e sai correndo
	alvo.atordoar(quadro_lambida / sprite.sprite_frames.get_animation_speed("lambida"))

func _on_quadro_mudou() -> void:
	if sprite.animation != &"lambida" or sprite.frame != quadro_lambida or not is_instance_valid(alvo):
		return
	alvo.tomar_susto("lambida", medo_lambida, self)
	alvo.direcao_correr = global_position.direction_to(alvo.global_position)
	alvo = null

# a comida vai em arco até o lugar escolhido e só vale depois de cair
func jogar_comida(comida: Node2D) -> void:
	comida.set_physics_process(false)
	var de = global_position
	var ate = destino_comida
	var tween = comida.create_tween()
	tween.tween_method(func(t: float):
		comida.global_position = de.lerp(ate, t) + Vector2(0, -sin(t * PI) * (40.0 + de.distance_to(ate) * 0.2)), 0.0, 1.0, 0.45)
	tween.tween_callback(comida.set_physics_process.bind(true))
	# a geleia fica no último quadro de parindo enquanto a abóbora está no ar
	tween.finished.connect(sprite.play.bind("parada"))

func virar_para(direcao: Vector2) -> void:
	sprite.flip_h = direcao.x > 0.0

func _on_animacao_acabou() -> void:
	if sprite.animation == &"parindo":
		GameManager.som.tocar("geleia_regurgitar")
		var comida = cena_comida.instantiate()
		comida.medo = medo_comida
		comida.fantasma = self
		GameManager.house.y_sort.add_child(comida)
		comida.global_position = global_position
		jogar_comida(comida)
		return
	alvo = null
	sprite.z_index = 0
	sprite.play("parada")
