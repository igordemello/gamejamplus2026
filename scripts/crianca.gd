extends Fantasma

const SEM_LUZ = preload("res://assets/sem_luz.tres")

# no corredor, que não é cômodo, vale esse raio
@export var raio_choro: float = 250.0
@export var medo_choro: int = 40
@export var duracao_choro: float = 1.5

# berro em cone, na direção que o jogador escolher
@export var medo_berro: int = 20
@export var raio_berro: float = 300.0
@export var abertura_berro: float = 70.0
@export var empurrao_berro: float = 180.0
@export var duracao_onda: float = 0.45

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var altura_sprite: float = sprite.position.y

var tempo_balanco: float = randf() * TAU

# o berro: as ondas que saem da boca (por cima de todo mundo) e a tremida dela
var ondas: Node2D
var direcao_berro: Vector2 = Vector2.RIGHT
var tempo_berro: float = 0.0

func _ready() -> void:
	escala_sprite = sprite.scale
	sprite.animation_finished.connect(sprite.play.bind("parada"))
	# A sombra permanece no chão enquanto a criança flutua.
	var sombra = Node2D.new()
	sombra.draw.connect(func():
		sombra.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
		sombra.draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.35)))
	add_child(sombra)
	move_child(sombra, 0)

	ondas = Node2D.new()
	ondas.material = SEM_LUZ
	ondas.draw.connect(_desenhar_ondas)
	add_child(ondas)

func _process(delta: float) -> void:
	super(delta)
	# Flutua como a Assassinada, inclinando o corpo durante o passeio.
	tempo_balanco += delta
	sprite.position.y = altura_sprite + roundf(sin(tempo_balanco * 2.5) * 3.0)
	var giro = sin(tempo_balanco * 5.0) * 0.12 if destino_passeio != Vector2.INF else 0.0
	sprite.rotation = lerpf(sprite.rotation, giro, minf(10.0 * delta, 1.0))
	if not (tween_pulinho and tween_pulinho.is_running()):
		var pixels = 0.0
		if not ocupado() and destino_passeio == Vector2.INF:
			pixels = roundf((sin(tempo_balanco * 2.0) + 1.0) / 2.0 * 4.0)
		var altura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_height()
		sprite.scale = Vector2(escala_sprite.x, escala_sprite.y + pixels / altura)

	if tempo_berro > 0.0:
		tempo_berro -= delta
		sprite.position.x = randi_range(-1, 1) if tempo_berro > 0.0 else 0
		ondas.queue_redraw()
	# mirando o berro: quem está no cone ganha o anel
	if mirando_berro():
		var direcao = global_position.direction_to(get_global_mouse_position())
		for npc in get_tree().get_nodes_in_group("npc"):
			npc.em_destaque = no_cone(npc, direcao)

func ocupado() -> bool:
	return sprite.animation == &"chorar" or tempo_berro > 0.0

func virar_para(direcao: Vector2) -> void:
	if absf(direcao.x) > 0.1:
		sprite.flip_h = direcao.x > 0.0

func mirando_berro() -> bool:
	var area_jogo = GameManager.house.ui.get_node("area_jogo")
	return area_jogo.mira_fantasma == self and area_jogo.mira_acao.metodo == &"berrar"

func area_de(acao: Acao) -> Dictionary:
	if acao.metodo != &"berrar":
		return area_comodo(raio_choro)
	# antes de mirar, só o alcance; mirando, o cone até o mouse
	if not mirando_berro():
		return area_raio(raio_berro)
	return {"centro": global_position, "raio": raio_berro, "direcao": global_position.direction_to(get_global_mouse_position()), "abertura": deg_to_rad(abertura_berro)}

func mira_valida(acao: Acao, onde: Vector2) -> bool:
	return acao.metodo == &"berrar" or super(acao, onde)

# no cone e sem parede no meio (o ve por último: é o teste mais caro, e a mira roda todo quadro)
func no_cone(npc: Npc, direcao: Vector2) -> bool:
	var ate = npc.global_position - global_position
	return ate.length() <= raio_berro and absf(direcao.angle_to(ate)) <= deg_to_rad(abertura_berro) / 2.0 and ve(npc.global_position)

# só chora se tiver exatamente uma pessoa no cômodo dela
func chorar() -> bool:
	var perto = get_tree().get_nodes_in_group("npc").filter(func(npc): return no_meu_comodo(npc.global_position, raio_choro))
	if perto.size() != 1:
		# o motivo aparece em cima dela (a fonte das onomatopeias não tem acento)
		onomatopeia("MUITA GENTE!" if perto.size() > 1 else "NINGUEM AQUI!", Color(0.6, 0.85, 1))
		return false

	virar_para(global_position.direction_to(perto[0].global_position))
	# Toca a folha inteira dentro da duração do choro e volta ao idle no fim.
	var frames = sprite.sprite_frames
	var velocidade = frames.get_frame_count("chorar") / frames.get_animation_speed("chorar") / maxf(duracao_choro, 0.01)
	sprite.play("chorar", velocidade)
	onomatopeia("BUAAA!", Color(0.6, 0.85, 1))
	GameManager.som.tocar("crianca", duracao_choro, 0.3)
	perto[0].tomar_susto("choro", medo_choro, self)
	return true

# berra pra onde o jogador clicou: assusta e empurra quem estiver no cone
func berrar(onde: Vector2) -> bool:
	direcao_berro = global_position.direction_to(onde)
	virar_para(direcao_berro)
	tempo_berro = duracao_onda
	onomatopeia("IIIIIIH!", Color(0.6, 0.85, 1))
	var som = GameManager.som.tocar("crianca", 0.8, 0.2)
	if som:
		som.pitch_scale = 1.4
	GameManager.house.camera.tremer(4.0)

	var pegos = get_tree().get_nodes_in_group("npc").filter(func(npc): return no_cone(npc, direcao_berro))
	var medo = medo_em_grupo(medo_berro, pegos.size())
	sentir_grupo(pegos)
	for npc in pegos:
		npc.velocity += global_position.direction_to(npc.global_position) * empurrao_berro
		npc.tomar_susto("berro", medo, self)
	return true

func congelar(sim: bool) -> void:
	if sim:
		tempo_berro = 0.0
		sprite.position.x = 0.0
		ondas.queue_redraw()
		sprite.play("parada")
		sprite.pause()
	else:
		sprite.play("parada")
	super(sim)

# três arcos saindo da boca no sentido do berro, abrindo e sumindo
func _desenhar_ondas() -> void:
	if tempo_berro <= 0.0:
		return
	var abertura = deg_to_rad(abertura_berro)
	var angulo = direcao_berro.angle()
	var boca = sprite.to_global(Vector2(10.0 if sprite.flip_h else -10.0, sprite.offset.y - 18.0))
	for i in 3:
		var t = clampf((duracao_onda - tempo_berro) / duracao_onda * 1.4 - i * 0.2, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var raio = 20.0 + t * (raio_berro - 20.0)
		# o mesmo cone do susto: o arco para na parede
		var pontos = GameManager.house.contorno_livre(global_position, raio_berro, 1.0, angulo - abertura / 2.0, angulo + abertura / 2.0, raio)
		for j in pontos.size():
			pontos[j] = ondas.to_local(pontos[j] + (boca - global_position) * (1.0 - t))
		ondas.draw_polyline(pontos, Color(0.8, 0.92, 1, (1.0 - t) * 0.8), 5.0 - 3.0 * t)
