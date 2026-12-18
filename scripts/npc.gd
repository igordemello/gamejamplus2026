extends CharacterBody2D
class_name Npc

# o que é informação (medidor, "!") e a alma ignoram a noite e as luzes
const SEM_LUZ = preload("res://assets/sem_luz.tres")
const ALMA = preload("res://assets/alma.gdshader")
const PAPEL = Color(0.86, 0.84, 0.76)
# o tipo do fantasma contra a fraqueza do npc, do que mais assusta pro que menos (Fantasma.CONTRA)
const CATEGORIAS = ["Fraqueza", "Eficaz", "Neutro", "Não eficaz"]
# quanto o medo da ação vale em cada categoria
const MEDO_CATEGORIA = [1.5, 1.25, 1.0, 0.5]
# nível de medo que revela cada categoria na ficha: o não eficaz no 1 ... a fraqueza no 4
const NIVEL_CATEGORIA = [4, 3, 2, 1]
# o nome de cada nível de medo (começa no 1). no 4 o fantasma da fraqueza que encher o medo mata do coração,
# no 5 ele foge (e encher o medo de novo com a fraqueza também mata)
const NOME_NIVEL = ["", "Normal", "Inquieto", "Assustado", "Insano", "Fugindo"]
const NIVEL_INFARTO = 4
# os emojis do nível de medo, 16x16 lado a lado (1 normal ... 5 fugindo): medidor, ficha e moradores usam
const FOLHA_EMOJIS = preload("res://assets/UI/nivelMedoEmojis.png")
static var emojis: Array[AtlasTexture] = []

@export var house: House
# animações desse npc (gotica.tres, cheerleader.tres...), precisa ter "andar" desenhada virada pra direita
@export var visual: SpriteFrames
# o nome do tipo vem do visual (metadata nome_tipo); preenchido aqui, vale no lugar
@export var nome_tipo: String = ""

@export var speed: float = 150.0
@export var acceleration: float = 600.0
@export var deceleration: float = 450.0

# gosto pessoal: a atividade da festa que ele escolhe mais vezes
@export_enum("aleatória", "dançar", "beber", "conversar", "descansar") var preferencia: String = "aleatória"
# atraído pelo poder do jogador: vai até lá e fica preso, sem nada tirar ele de lá
var atraido: bool = false
var ponto_atraido: Vector2
var tempo_preso: float = 0.0
# a comida da geleia até onde ele está indo
var indo_comer: Node2D
# chance de, em vez de ir pra um ponto da festa, só dar uma volta por algum cômodo
@export var chance_zanzar: float = 0.1
# nunca fica mais que isso parado no mesmo lugar, seja qual for o ponto da festa
@export var tempo_max_parado: float = 12.0

# ponto da festa (ponto_festa.gd) onde ele está ou pra onde está indo
var ponto
var ultimo_ponto
# quanto tempo ainda fica fazendo o que está fazendo depois de chegar
var tempo_atividade: float = 0.0

@onready var agent: NavigationAgent2D = $NavigationAgent2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var altura_sprite: float = sprite.position.y
@onready var escala_sprite: Vector2 = sprite.scale
var tween_pulo: Tween
# estica/amassa do susto, multiplica a escala do desenho
var deformacao: Vector2 = Vector2.ONE
# "!" de quadrinho em cima da cabeça (some até o primeiro susto)
@onready var exclamacao: Label = $exclamacao
var tween_exclamacao: Tween
# barrinha de medo em cima da cabeça (desenhada no sinal draw)
var medidor: Node2D
var barra_mostrada: float = 0.0
var alfa_medidor: float = 0.0
# chegou na saída e está sumindo
var saindo: bool = false
# o mouse está nele (a area_jogo marca): anel de papel no chão, por baixo do desenho
var em_destaque: bool = false
# arrastando a carta da possuída e dá pra possuir ele (a area_jogo marca): fica esbranquiçado
var possuivel_agora: bool = false
var branco: Sprite2D
var anel: Node2D
var alfa_anel: float = 0.0

# o tipo de fantasma (Fantasma.Tipo) que mais assusta e mata esse npc do coração: vem do visual (metadata fraqueza)
var fraqueza: int = 0
# sustos a mais (além do +1 do nível) quando ele infarta
@export var bonus_infarto: int = 2
# os pontos de susto são divididos por isso (os inimigos têm 2)
@export var resistencia: float = 1.0
# um dos marcados pra morrer (objetivo): caveira vermelha em cima da cabeça
var marcado: bool = false
var marca: Sprite2D
# a caveira fica perto da cabeça e sobe pra cima do medidor enquanto ele aparece
var altura_marca: float = 0.0
var altura_marca_perto: float = 0.0
var topo_desenho: float = 0.0
# cor fixa do desenho; os clarões do infarto voltam pra ela
var cor_sprite: Color = Color.WHITE

# respiração parado: quantos pixels de tela o desenho cresce e a velocidade (assustado fica ofegante)
@export var pixels_respiracao: int = 4
@export var velocidade_respiracao: float = 2.0
@export var velocidade_ofegante: float = 7.0
# cada um começa num ponto da respiração, senão todos respiram juntos
var tempo_respiracao: float = randf() * TAU

var navigation_ready: bool = false

@export var nivel_medo: int = 1
@export_range(0.0, 100.0) var barra_susto: float = 0.0

# sanidade: o escudo contra os fantasmas. cheia, só (1 - escudo) do medo entra; toda ação de fantasma
# também tira sanidade (Fantasma.SANIDADE_POR_TIER: tier baixo tira mais) e ela nunca volta
@export var sanidade_maxima: float = 100.0
@export_range(0.0, 1.0) var escudo: float = 0.5
var sanidade: float = 100.0
# o medo cai sozinho, por segundo com a sanidade cheia (sem sanidade, não cai)
@export var queda_medo: float = 2.0
# a mesma ação de novo no mesmo npc rende isso vezes a cada repetição; cada repetição é esquecida nesse tempo
@export var perda_repeticao: float = 0.5
@export var tempo_esquecer: float = 8.0
# ação -> [repetições, quando foi], em tempo de jogo
var repeticoes: Dictionary = {}
var tempo_jogo: float = 0.0
# fugindo (nível 5) ele leva muito mais medo
@export var medo_fugindo: float = 2.0
# do nível 2 em diante passa medo por segundo pra quem está perto; assustado (3 em diante), mais
@export var medo_passivo: float = 1.0
@export var medo_passivo_assustado: float = 2.0
@export var raio_passivo: float = 120.0
var tempo_fofoca: float = 3.0

enum Estado {
	Normal,
	Assustado,
	Insano,
	Infarta,
	Foge
}

var current_estado = Estado.Normal

@export var reducao_por_nivel: float = 0.05
# sem uso: o mesmo susto repetido seguido já não é ignorado
var last_susto: String = ""

@export var distancia_fuga: float = 15.0

@export var velocidade_correr: float = 300.0
@export var duracao_stun: float = 3.0

# quando diferente de zero o npc corre reto até bater numa parede e fica atordoado
var direcao_correr: Vector2 = Vector2.ZERO
var tempo_stun: float = 0.0
var suspenso_por: Fantasma
var altura_suspensao: float = 0.0
var escala_cabeca_suspensa: float = 1.0
var altura_extra_cabeca: float = 0.0
var desenho_suspenso: Node2D
# quanto da barra de susto cai por segundo enquanto está atordoado
var dreno_medo: float = 0.0
# enquanto for > 0 anda com o dobro da velocidade (fugindo pra outro cômodo)
var tempo_correndo: float = 0.0
# quanto tempo corre depois de levar um susto num cômodo
@export var tempo_fuga_comodo: float = 3.0
# segundos tentando andar sem sair do lugar até desistir do destino
const TEMPO_TRAVADO = 3.0
# parado, abre espaço de quem estiver mais perto que isso, pra dar pra ver cada um
const DISTANCIA_SOCIAL = 72.0
const VELOCIDADE_AFASTAR = 70.0
var tempo_sem_andar: float = 0.0
var ultimo_lugar: Vector2

func _ready() -> void:
	# convidado colocado no level não precisa apontar pra casa: ela se registra antes dos filhos
	if house == null:
		house = GameManager.house
	exclamacao.modulate.a = 0.0
	if visual:
		sprite.sprite_frames = visual
		# desenho menor que os outros (psicopata) vem com metadata "escala" no .tres
		escala_sprite *= visual.get_meta("escala", 1.0)
		sprite.scale = escala_sprite
	# os sheets atuais têm 8 pixels vazios embaixo dos pés; compensa para encostar na sombra
	sprite.offset.y = 8.0 - sprite.sprite_frames.get_frame_texture("andar", 0).get_height() / 2.0
	# topo do quadro do desenho; o medidor de medo e a caveira de marcado ficam em cima dele
	topo_desenho = sprite.position.y + (sprite.offset.y - sprite.sprite_frames.get_frame_texture("andar", 0).get_height() / 2.0) * escala_sprite.y
	fraqueza = Fantasma.Tipo[sprite.sprite_frames.get_meta("fraqueza")]
	sanidade = sanidade_maxima
	medidor = Node2D.new()
	medidor.z_index = 2
	medidor.position = Vector2(0, topo_desenho - 16.0)
	medidor.material = SEM_LUZ
	medidor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(medidor)
	medidor.draw.connect(_desenhar_medidor)
	# sombra no chão, embaixo dos pés (fica no lugar quando ele pula de susto)
	var sombra = Node2D.new()
	sombra.position = Vector2(0, altura_sprite)
	sombra.draw.connect(func():
		sombra.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
		sombra.draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.35)))
	add_child(sombra)
	move_child(sombra, 0)
	anel = Node2D.new()
	anel.position = Vector2(0, altura_sprite)
	anel.material = SEM_LUZ
	anel.draw.connect(_desenhar_anel)
	add_child(anel)
	move_child(anel, 1)
	if preferencia == "aleatória":
		preferencia = ["dançar", "beber", "conversar", "descansar"].pick_random()
	# não tem física de parede, e um npc parado numa porta não pode travar quem vem atrás
	collision_mask = 0
	# cada um no seu passo
	speed *= randf_range(0.85, 1.15)
	await initialize_navigation()
	# já está na festa: fica um tempo onde foi colocado antes de sair, cada um no seu tempo
	agent.target_position = global_position
	tempo_atividade = randf_range(0.0, tempo_max_parado)
	navigation_ready = true

func _process(delta: float) -> void:
	$Label.text = str(nivel_medo) +" - "+ str(roundi(barra_susto)) + "/100"
	# o anel aparece e some em tempo real (a lore abre com o mundo em câmera lenta)
	var quer_anel = em_destaque and is_in_group("npc") and current_estado != Estado.Infarta
	var alfa_antes = alfa_anel
	alfa_anel = move_toward(alfa_anel, 1.0 if quer_anel else 0.0, 8.0 * minf(delta / maxf(Engine.time_scale, 0.01), 0.05))
	if alfa_anel > 0.0 or alfa_antes > 0.0:
		anel.queue_redraw()
	esbranquecer(possuivel_agora and is_in_group("npc"))
	if marca:
		marca.position.y = roundf(lerpf(altura_marca_perto, altura_marca, alfa_medidor)) + roundf(sin(Time.get_ticks_msec() / 300.0) * 2.0) - altura_suspensao - altura_extra_cabeca
	if current_estado == Estado.Infarta:
		processar_infarto(delta)
		return

	# a barra enche e esvazia suave; o medidor aparece quando tem algum medo
	barra_mostrada = lerpf(barra_mostrada, barra_susto, minf(12.0 * delta, 1.0))
	alfa_medidor = move_toward(alfa_medidor, 1.0 if barra_susto > 0.0 or nivel_medo > 1 or sanidade < sanidade_maxima else 0.0, 4.0 * delta)
	medidor.scale = medidor.scale.lerp(Vector2.ONE, minf(10.0 * delta, 1.0))
	medidor.queue_redraw()

	# sendo arrastado pelo poder de atrair: inclina pra onde está indo; depois volta a ficar reto
	var inclinacao = 0.0
	if altura_suspensao > 0.0:
		inclinacao = sin(tempo_jogo * 23.0) * 0.15
	elif atraido and not agent.is_navigation_finished():
		inclinacao = clampf(velocity.x / 800.0, -0.35, 0.35)
	if inclinacao != 0.0 or sprite.rotation != 0.0:
		sprite.rotation = lerpf(sprite.rotation, inclinacao, minf(12.0 * delta, 1.0))
		if absf(sprite.rotation) < 0.005 and inclinacao == 0.0:
			sprite.rotation = 0.0

	# parado fica no primeiro quadro; andando vira pro lado que está indo
	if altura_suspensao > 0.0:
		# As pernas se agitam enquanto a vítima tenta escapar.
		sprite.play("andar")
		sprite.speed_scale = 2.4
		sprite.scale = escala_sprite * deformacao
	elif velocity.length() > 10.0:
		sprite.play("andar")
		# correndo ou fugindo as pernas vão no dobro
		sprite.speed_scale = 2.0 if tempo_correndo > 0.0 or current_estado == Estado.Foge else 1.0
		sprite.scale = escala_sprite * deformacao
		if absf(velocity.x) > 5.0:
			sprite.flip_h = velocity.x < 0.0
	else:
		sprite.stop()
		respirar(delta)
		olhar_pro_ponto()

func _physics_process(delta: float) -> void:
	if not navigation_ready or current_estado == Estado.Infarta:
		return
	tempo_jogo += delta
	# o medo cai sozinho, mais devagar quanto menos sanidade sobrou
	barra_susto = maxf(barra_susto - queda_medo * sanidade / sanidade_maxima * delta, 0.0)
	if nivel_medo >= 2 and current_estado != Estado.Foge:
		espalhar_medo(delta)

	# STUN / CORRENDO
	if tempo_stun > 0.0:
		tempo_stun -= delta
		barra_susto = maxf(barra_susto - dreno_medo * delta, 0.0)
		return
	if is_instance_valid(suspenso_por):
		return

	tempo_correndo = maxf(tempo_correndo - delta, 0.0)

	# ATRAÍDO
	if atraido:
		direcao_correr = Vector2.ZERO
		processar_atraido(delta)
		return

	if direcao_correr != Vector2.ZERO:
		# para na parede e também no móvel (que não é parede, só fica fora da malha)
		var frente = global_position + direcao_correr * 20.0
		if house.eh_parede(frente) or house.ponto_na_casa(frente).distance_to(frente) > 1.0:
			direcao_correr = Vector2.ZERO
			atordoar(duracao_stun)
			return
		velocity = direcao_correr * velocidade_correr
		move_and_slide()
		return

	# FUGA
	if current_estado == Estado.Foge:
		# fim do caminho é o mais perto da saída que dá pra chegar: sai por ali, nunca fica parado
		if agent.is_navigation_finished() or global_position.distance_to(house.ponto_fuga.global_position) <= distancia_fuga:
			sair_da_festa()
			return

		mover_npc(delta)
		return

	# FESTA
	if agent.is_navigation_finished():
		velocity = velocity.move_toward(
			abrir_espaco() * VELOCIDADE_AFASTAR,
			deceleration * delta
		)
		move_and_slide()
		ficar_na_malha()

		tempo_atividade -= delta
		if tempo_atividade <= 0.0:
			escolher_atividade()
		return

	mover_npc(delta)

func mover_npc(delta: float) -> void:
	var next_point = proximo_ponto()
	# desvia de leve de quem está colado, sem sair do caminho
	var direction = (global_position.direction_to(next_point) + abrir_espaco() * 0.4).normalized()

	var rapido = 2.0 if tempo_correndo > 0.0 or current_estado == Estado.Foge else 1.0
	var target_velocity = direction * speed * rapido

	velocity = velocity.move_toward(
		target_velocity,
		acceleration * rapido * delta
	)

	move_and_slide()
	ficar_na_malha()
	verificar_travado(delta)

# o agente troca de ponto uns 20 px antes da quina: indo direto pro próximo, ele cortava a quina por dentro
# da parede, a malha puxava ele de volta pro outro lado dela e ele ficava preso. vai até a quina primeiro
func proximo_ponto() -> Vector2:
	var caminho = agent.get_current_navigation_path()
	var i = agent.get_current_navigation_path_index()
	if i >= 1 and i < caminho.size():
		var quina = caminho[i - 1]
		# o caminho às vezes repete a quina: a direção de chegada é a do ponto anterior diferente dela
		var antes = i - 2
		while antes >= 0 and caminho[antes].distance_to(quina) < 1.0:
			antes -= 1
		if antes >= 0 and global_position.distance_to(quina) < agent.path_desired_distance + 4.0 and (global_position - quina).dot(quina - caminho[antes]) < 0.0:
			return quina
	return agent.get_next_path_position()

# não tem física de parede: com inércia ele cortava as quinas e entrava nelas. a malha da casa é o limite
func ficar_na_malha() -> void:
	var ponto_malha = house.ponto_na_casa(global_position)
	# só corrige o que dá pra ter andado num quadro: com a malha ainda carregando o ponto vem (0, 0)
	var distancia = global_position.distance_to(ponto_malha)
	if distancia > 0.5 and distancia < 40.0:
		global_position = ponto_malha

# direção pra longe de quem está colado nele (zero se ninguém está)
func abrir_espaco() -> Vector2:
	var longe = Vector2.ZERO
	for outro in get_tree().get_nodes_in_group("npc"):
		if outro == self:
			continue
		var distancia = global_position.distance_to(outro.global_position)
		if distancia < DISTANCIA_SOCIAL:
			var lado = outro.global_position.direction_to(global_position) if distancia > 1.0 else Vector2.from_angle(randf() * TAU)
			longe += lado * (1.0 - distancia / DISTANCIA_SOCIAL)
	return longe.limit_length(1.0)

# gente na frente ou fora da malha: em vez de ficar empurrando, desiste do destino e procura outro
func verificar_travado(delta: float) -> void:
	if global_position.distance_to(ultimo_lugar) > 20.0:
		ultimo_lugar = global_position
		tempo_sem_andar = 0.0
		return
	tempo_sem_andar += delta
	if tempo_sem_andar < TEMPO_TRAVADO:
		return
	tempo_sem_andar = 0.0
	if atraido:
		agent.target_position = ponto_atraido
	elif current_estado == Estado.Foge:
		agent.target_position = house.ponto_fuga.global_position
	else:
		escolher_atividade()

func initialize_navigation() -> void:
	var navigation_map = agent.get_navigation_map()

	while NavigationServer2D.map_get_iteration_id(navigation_map) == 0:
		await get_tree().physics_frame
	

# escolhe o que fazer agora: quase sempre um ponto da festa com vaga (o gosto dele pesa mais),
# às vezes só dar uma volta. outro_comodo = tem que ser longe do cômodo onde ele está
func escolher_atividade(outro_comodo: bool = false) -> void:
	if atraido:
		return
	indo_comer = null
	sair_do_ponto()
	var meu_comodo = house.comodo_em(global_position)
	var opcoes = get_tree().get_nodes_in_group("ponto_festa").filter(func(p):
		return p.tem_vaga() and p != ultimo_ponto and not (outro_comodo and house.comodo_em(p.global_position) == meu_comodo)
	)
	if opcoes.is_empty() or (not outro_comodo and randf() < chance_zanzar):
		zanzar(meu_comodo if outro_comodo else "")
		return

	var pesos = opcoes.map(peso_do_ponto)
	var sorteio = randf() * pesos.reduce(func(a, b): return a + b)
	ponto = opcoes[-1]
	for i in opcoes.size():
		sorteio -= pesos[i]
		if sorteio <= 0.0:
			ponto = opcoes[i]
			break
	ponto.ocupantes.append(self)
	agent.target_position = ponto.lugar_livre()
	tempo_atividade = minf(randf_range(ponto.tempo_min, ponto.tempo_max), tempo_max_parado)

# quanto ele quer ir pra esse ponto
func peso_do_ponto(p) -> float:
	var peso = 1.0
	if assustado():
		# assustado não quer saber de dançar: quer ficar perto de gente
		peso = {"dançar": 0.2, "conversar": 4.0}.get(p.atividade, 1.0)
	elif p.atividade == preferencia:
		peso = 5.0
	# prefere o que está mais perto, senão a casa inteira vira corredor
	return peso / (1.0 + global_position.distance_to(p.global_position) / 800.0)

# dá uma volta rápida até um lugar qualquer de algum cômodo
func zanzar(fora_de: String = "") -> void:
	var regioes = house.regionsHouse.filter(func(r): return r.name != fora_de)
	agent.target_position = get_random_point_in_region(regioes.pick_random())
	tempo_atividade = randf_range(2.0, 5.0)

func sair_do_ponto() -> void:
	if ponto:
		ponto.ocupantes.erase(self)
		ultimo_ponto = ponto
		ponto = null

# parado no ponto: vira pro meio da roda (com folga, pra não ficar virando quando está bem no meio)
func olhar_pro_ponto() -> void:
	if ponto == null or not agent.is_navigation_finished():
		return
	var dx = ponto.global_position.x - global_position.x
	if absf(dx) > 8.0:
		sprite.flip_h = dx < 0.0

func get_random_point_in_region(region: NavigationRegion2D) -> Vector2:
	var nav_polygon = region.navigation_polygon

	if nav_polygon == null:
		return region.global_position

	var vertices = nav_polygon.get_vertices()
	var triangles: Array = []
	var total_area: float = 0.0

	for i in range(nav_polygon.get_polygon_count()):
		var indices = nav_polygon.get_polygon(i)

		if indices.size() < 3:
			continue

		var a = vertices[indices[0]]

		for j in range(1, indices.size() - 1):
			var b = vertices[indices[j]]
			var c = vertices[indices[j + 1]]

			var area = abs((b - a).cross(c - a)) / 2.0

			if area <= 0.0:
				continue

			triangles.append([a, b, c, area])
			total_area += area

	if total_area <= 0.0:
		return region.global_position

	var random_area = randf() * total_area

	for triangle in triangles:
		random_area -= triangle[3]

		if random_area <= 0.0:
			var a = triangle[0]
			var b = triangle[1]
			var c = triangle[2]

			var r1 = sqrt(randf())
			var r2 = randf()

			var local_point = (
				(1.0 - r1) * a
				+ r1 * (1.0 - r2) * b
				+ r1 * r2 * c
			)

			return region.to_global(local_point)

	return region.global_position

# fantasma = quem assustou (null no objeto levitável e no interruptor, que não passam pela sanidade).
# susto de fantasma: o tipo contra a fraqueza, a sanidade (escudo) e a repetição da mesma ação mudam o medo,
# e a sanidade cai junto (só o medo sente a repetição)
func tomar_susto(susto: String, pontosDeSusto: int, fantasma: Fantasma = null, infarto_qualquer_tipo: bool = false) -> void:
	if current_estado == Estado.Infarta:
		return
	if pontosDeSusto <= 0:
		return

	# quanto mais alto o nível, mais difícil passar pro próximo
	var multiplicador_nivel = 1.0 / (1.0 + (nivel_medo - 1) * reducao_por_nivel)
	var pontos_recebidos = pontosDeSusto * multiplicador_nivel * house.intensidade_susto(global_position) / resistencia
	if fantasma:
		pontos_recebidos *= MEDO_CATEGORIA[categoria(fantasma.tipo)]
		pontos_recebidos *= 1.0 - escudo * sanidade / sanidade_maxima
		pontos_recebidos *= cansaco(susto)
		sanidade = maxf(sanidade - pontosDeSusto * Fantasma.SANIDADE_POR_TIER.get(fantasma.tier, 0.3) / resistencia, 0.0)
		if susto != "invocacao":
			house.tutorial.registrar_susto_de_habilidade()
	if nivel_medo >= 5:
		pontos_recebidos *= medo_fugindo

	pular_de_susto()
	# no raio de um cavaleiro levitando o susto saiu dobrado: mostra isso
	for cavaleiro in get_tree().get_nodes_in_group("levitacao"):
		if global_position.distance_to(cavaleiro.global_position) <= cavaleiro.raio_levitacao:
			cavaleiro.reforcar(self)
	house.registrar_susto(global_position)
	somar_medo(pontos_recebidos, fantasma, infarto_qualquer_tipo)

# quanto a mesma ação ainda rende nele: perda_repeticao a cada vez, e cada vez é esquecida em tempo_esquecer
func cansaco(susto: String) -> float:
	var vezes = 0.0
	if repeticoes.has(susto):
		vezes = maxf(repeticoes[susto][0] - (tempo_jogo - repeticoes[susto][1]) / tempo_esquecer, 0.0)
	repeticoes[susto] = [vezes + 1.0, tempo_jogo]
	return pow(perda_repeticao, vezes)

# enche a barra; cheia, sobe de nível. do 4 pro 5 o fantasma da fraqueza mata do coração em vez de fazer fugir,
# e no 5 (fugindo) encher de novo com a fraqueza também mata. sem fantasma (objetos, medo passivo) ninguém foge
func somar_medo(pontos: float, fantasma: Fantasma = null, infarto_qualquer_tipo: bool = false) -> void:
	if current_estado == Estado.Infarta:
		return
	barra_susto = minf(barra_susto + pontos, 100.0)
	if barra_susto < 100.0:
		return
	if nivel_medo >= NIVEL_INFARTO and (infarto_qualquer_tipo or mata_do_coracao(fantasma)):
		infartar()
		return
	if nivel_medo >= 5:
		return
	# os inimigos e quem está atraído também não fogem: só saem infartados
	if nivel_medo == 4 and (fantasma == null or is_in_group("inimigo") or atraido):
		barra_susto = 99.0
		return
	subir_nivel()

func subir_nivel() -> void:
	barra_susto = 0.0
	nivel_medo += 1
	GameManager.sustos += 1
	GameManager.total_sustos += 1
	house.pontuar("susto")
	# a moeda de susto pula da cabeça e voa até o saldo
	house.ui.ganhar_moedas(get_global_transform_with_canvas() * Vector2(0, -144), 1)
	mostrar_exclamacao("!!")
	var foge = nivel_medo >= 5
	if not foge:
		GameManager.som.gritar()
	var texto = "SOCORRO!" if foge else ("PIROU!" if nivel_medo == 4 else ["AAAH!", "EEEK!", "AI AI AI!", "SOCORRO!"].pick_random())
	Onomatopeia.soltar(texto, global_position + Vector2(randf_range(-40.0, 40.0), -219.0), Color(1, 0.95, 0.6), 4.0 if foge else 3.0)
	# peso: tela treme, câmera dá um tranco e o jogo congela um instante (mais forte quando ele foge)
	house.camera.tremer(7.0 if foge else 3.0)
	house.camera.chutar(0.07 if foge else 0.03)
	GameManager.hitstop(0.15 if foge else 0.06)
	house.pos.chutar(5.0 if foge else 2.5)
	house.piscar_luzes(global_position, 0.6 if foge else 0.3)
	# quem já está fugindo (amanheceu) continua fugindo, mesmo subindo de nível
	if current_estado == Estado.Foge:
		pass
	elif nivel_medo == 2:
		current_estado = Estado.Normal
	elif nivel_medo == 3:
		current_estado = Estado.Assustado
	elif nivel_medo == 4:
		current_estado = Estado.Insano
	else:
		fugir()
	# só foge do cômodo quando o medo sobe de nível
	fugir_do_comodo()

func assustado() -> bool:
	return current_estado == Estado.Assustado or current_estado == Estado.Insano

# do nível 2 em diante ele comenta o que viu com quem está perto: passa um medinho sem fantasma (não tira
# sanidade e não faz ninguém fugir), mais forte quando ele já está assustado
func espalhar_medo(delta: float) -> void:
	var por_segundo = medo_passivo if nivel_medo == 2 else medo_passivo_assustado
	var contou = false
	for outro in get_tree().get_nodes_in_group("npc"):
		if outro != self and global_position.distance_to(outro.global_position) < raio_passivo and house.linha_livre(global_position, outro.global_position):
			outro.somar_medo(por_segundo * delta)
			contou = true
	tempo_fofoca -= delta
	if contou and tempo_fofoca <= 0.0:
		tempo_fofoca = randf_range(5.0, 9.0)
		Onomatopeia.soltar(["PSST!", "VOCE VIU?", "TEM ALGO AQUI!", "OUVIU ISSO?"].pick_random(),
			global_position + Vector2(0, -200), PAPEL, 2.0)


# o mouse está em cima do desenho: o retângulo do quadro, já com escala, respiração e flip
func mouse_em_cima() -> bool:
	return desenho_contem(sprite.get_global_mouse_position())

func desenho_contem(pos: Vector2) -> bool:
	var tamanho = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size()
	var largura_extra = tamanho.x * (escala_cabeca_suspensa - 1.0)
	var altura_extra = altura_extra_cabeca / sprite.scale.y
	var area = Rect2(sprite.offset - tamanho / 2.0 - Vector2(largura_extra / 2.0, altura_extra), tamanho + Vector2(largura_extra, altura_extra))
	return area.has_point(sprite.to_local(pos))

# nome do tipo, do npc ou, se ele não tiver, do visual
func dados_lore() -> Dictionary:
	return {"nome": nome_tipo if nome_tipo != "" else sprite.sprite_frames.get_meta("nome_tipo", "")}

# os tipos de fantasma na ordem de CATEGORIAS: fraqueza, eficaz, neutro, não eficaz
func tipos_por_categoria() -> Array:
	return [fraqueza] + Fantasma.CONTRA[fraqueza]

# índice em CATEGORIAS do tipo de fantasma contra esse npc
func categoria(tipo: int) -> int:
	return tipos_por_categoria().find(tipo)

# elipse no chão em volta dos pés, pulsando de leve
func _desenhar_anel() -> void:
	if alfa_anel <= 0.01:
		return
	var raio = 30.0 * (1.0 + sin(Time.get_ticks_msec() / 1000.0 * 5.0) * 0.06)
	anel.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	anel.draw_circle(Vector2.ZERO, raio, Color(PAPEL, 0.14 * alfa_anel))
	anel.draw_arc(Vector2.ZERO, raio, 0.0, TAU, 48, Color(PAPEL, alfa_anel), 3.0, true)

# pulinho de susto, só no desenho (a posição do npc não muda)
func pular_de_susto() -> void:
	if tween_pulo:
		tween_pulo.kill()
	tween_pulo = create_tween()
	# sobe esticado, cai quicando e amassa na chegada
	tween_pulo.tween_property(sprite, "position:y", altura_sprite - 14.0, 0.08).set_ease(Tween.EASE_OUT)
	tween_pulo.parallel().tween_property(self, "deformacao", Vector2(0.85, 1.2), 0.08)
	tween_pulo.tween_property(sprite, "position:y", altura_sprite, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween_pulo.parallel().tween_property(self, "deformacao", Vector2(1.15, 0.85), 0.08).set_delay(0.06)
	tween_pulo.tween_property(self, "deformacao", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# pisca claro na hora do susto
	sprite.modulate = Color(2.0, 2.0, 2.0)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.2)
	medidor.scale = Vector2(1.4, 1.4)
	mostrar_exclamacao("!")

# uma cópia branca do desenho por cima, piscando (como a silhueta do ponto da armadura)
func esbranquecer(sim: bool) -> void:
	if not sim:
		if branco:
			branco.hide()
		return
	if branco == null:
		branco = Sprite2D.new()
		branco.material = ShaderMaterial.new()
		branco.material.shader = preload("res://assets/alma.gdshader")
		branco.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.add_child(branco)
	branco.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	branco.offset = sprite.offset
	branco.flip_h = sprite.flip_h
	branco.modulate.a = 0.45 + 0.15 * sin(Time.get_ticks_msec() / 200.0)
	branco.show()

# "!" de quadrinho em cima da cabeça
func mostrar_exclamacao(texto: String) -> void:
	# por cima do medidor e da caveira do marcado, que são criados depois
	move_child(exclamacao, -1)
	exclamacao.text = texto
	exclamacao.modulate.a = 1.0
	exclamacao.scale = Vector2(0.2, 0.2)
	exclamacao.rotation = randf_range(-0.25, 0.25)
	if tween_exclamacao:
		tween_exclamacao.kill()
	tween_exclamacao = exclamacao.create_tween()
	tween_exclamacao.tween_property(exclamacao, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween_exclamacao.tween_interval(0.35)
	tween_exclamacao.tween_property(exclamacao, "modulate:a", 0.0, 0.2)

# o emoji do nível de medo (1 a 5), recortado da folha
static func emoji(nivel: int) -> AtlasTexture:
	if emojis.is_empty():
		for i in 5:
			var recorte = AtlasTexture.new()
			recorte.atlas = FOLHA_EMOJIS
			recorte.region = Rect2(i * 16, 0, 16, 16)
			emojis.append(recorte)
	return emojis[clampi(nivel, 1, 5) - 1]

# barra de medo com o emoji do nível em cima e a sanidade embaixo
func _desenhar_medidor() -> void:
	if alfa_medidor <= 0.01:
		return
	if current_estado == Estado.Infarta:
		desenhar_monitor()
		return
	var a = alfa_medidor
	var largura = 60.0
	var barra = Rect2(-largura / 2.0, 0, largura, 8)
	medidor.draw_rect(barra.grow(2.0), Color(0, 0, 0, a))
	medidor.draw_rect(barra, Color(0.25, 0.25, 0.25, a))
	medidor.draw_rect(Rect2(barra.position, Vector2(largura * barra_mostrada / 100.0, 8)), Color(1, 1, 1, a))
	# o emoji do nível no meio, em cima da barra
	medidor.draw_texture(emoji(nivel_medo), Vector2(-8, -20), Color(1, 1, 1, a))
	# a sanidade numa barrinha fina embaixo: o escudo que segura o medo
	var escudo_rect = Rect2(-largura / 2.0, 12, largura, 3)
	medidor.draw_rect(escudo_rect.grow(1.5), Color(0, 0, 0, a))
	medidor.draw_rect(escudo_rect, Color(0.25, 0.25, 0.25, a))
	medidor.draw_rect(Rect2(escudo_rect.position, Vector2(largura * sanidade / sanidade_maxima, 3)), Color(PAPEL, a))

# o peito sobe e desce esticando o desenho pra cima (o pivô do sprite fica nos pés).
# cresce sempre em pixel inteiro de tela: escala quebrada em pixel art fica piscando
func respirar(delta: float) -> void:
	var velocidade = velocidade_ofegante if assustado() else velocidade_respiracao
	tempo_respiracao += delta * velocidade
	var pixels = roundf((sin(tempo_respiracao) + 1.0) / 2.0 * pixels_respiracao)
	var altura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_height()
	sprite.scale = Vector2(escala_sprite.x, escala_sprite.y + pixels / altura) * deformacao

func atordoar(tempo: float, dreno: float = 0.0) -> void:
	if current_estado == Estado.Infarta:
		return
	tempo_stun = tempo
	dreno_medo = dreno
	velocity = Vector2.ZERO

# A Assassinada controla o movimento e levanta o desenho sobre a sombra.
func suspender(fantasma: Fantasma) -> bool:
	if not is_in_group("npc") or is_instance_valid(suspenso_por):
		return false
	suspenso_por = fantasma
	sair_do_ponto()
	indo_comer = null
	direcao_correr = Vector2.ZERO
	velocity = Vector2.ZERO
	return true

func levitar_suspenso(altura: float, escala_cabeca: float = 1.0) -> void:
	var quadro = sprite.sprite_frames.get_frame_texture("andar", 0)
	sprite.offset.y = 8.0 - quadro.get_height() / 2.0 - altura / sprite.scale.y
	var extra = corte_cabeca(quadro.get_height()) * (escala_cabeca - 1.0) * sprite.scale.y
	medidor.position.y = topo_desenho - 16.0 - altura - extra
	exclamacao.position.y += altura_suspensao + altura_extra_cabeca - altura - extra
	altura_suspensao = altura
	altura_extra_cabeca = extra
	escala_cabeca_suspensa = escala_cabeca
	if escala_cabeca > 1.0:
		if not is_instance_valid(desenho_suspenso):
			desenho_suspenso = Node2D.new()
			desenho_suspenso.self_modulate = sprite.self_modulate
			desenho_suspenso.draw.connect(desenhar_cabeca_inchada)
			sprite.add_child(desenho_suspenso)
			sprite.self_modulate.a = 0.0
		desenho_suspenso.queue_redraw()
	elif is_instance_valid(desenho_suspenso):
		sprite.self_modulate = desenho_suspenso.self_modulate
		desenho_suspenso.hide()
		desenho_suspenso.queue_free()
		desenho_suspenso = null

# Os sprites têm o pescoço na mesma altura, salvo visuais menores como a criança.
func corte_cabeca(altura: float) -> float:
	return clampf(float(sprite.sprite_frames.get_meta("corte_cabeca", roundf(altura * 0.42))), 1.0, altura - 1.0)

# Redesenha o corpo no tamanho normal e aumenta apenas o pedaço da cabeça, ancorado no pescoço.
func desenhar_cabeca_inchada() -> void:
	var textura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var tamanho = textura.get_size()
	var corte = corte_cabeca(tamanho.y)
	var origem = -tamanho / 2.0
	var corpo = Rect2(0.0, corte, tamanho.x, tamanho.y - corte)
	var cabeca = Rect2(0.0, 0.0, tamanho.x, corte)
	var tamanho_cabeca = cabeca.size * escala_cabeca_suspensa
	var pos_cabeca = origem + Vector2((tamanho.x - tamanho_cabeca.x) / 2.0, corte - tamanho_cabeca.y)
	var transformacao = Transform2D(0.0, Vector2(-1.0, 1.0) if sprite.flip_h else Vector2.ONE, 0.0, sprite.offset)
	# O corpo balança a partir do pescoço, enquanto a cabeça permanece presa.
	var pescoco = origem + Vector2(tamanho.x / 2.0, corte)
	var giro = sin(tempo_jogo * 17.0) * 0.20 + sin(tempo_jogo * 31.0) * 0.07
	var balanco = Transform2D(giro, pescoco) * Transform2D(0.0, -pescoco)
	desenho_suspenso.draw_set_transform_matrix(transformacao * balanco)
	desenho_suspenso.draw_texture_rect_region(textura, Rect2(origem + corpo.position, corpo.size), corpo)
	desenho_suspenso.draw_set_transform_matrix(transformacao)
	desenho_suspenso.draw_texture_rect_region(textura, Rect2(pos_cabeca, tamanho_cabeca), cabeca)

func soltar_suspensao() -> void:
	suspenso_por = null
	levitar_suspenso(0.0)
	sprite.stop()
	sprite.speed_scale = 1.0
	sprite.rotation = 0.0
	if is_instance_valid(agent) and agent.is_inside_tree():
		if atraido or current_estado == Estado.Foge:
			agent.target_position = agent.target_position
		else:
			agent.target_position = global_position
			tempo_atividade = 0.0

# um inimigo (o padre) vem falar com ele: para onde está e espera. correndo, fugindo ou atraído, não
func esperar_inimigo() -> void:
	if atraido or tempo_correndo > 0.0 or direcao_correr != Vector2.ZERO or current_estado == Estado.Foge or current_estado == Estado.Infarta:
		return
	agent.target_position = global_position
	tempo_atividade = maxf(tempo_atividade, 0.5)

func pode_ser_atraido() -> bool:
	return is_in_group("npc") and current_estado != Estado.Foge and current_estado != Estado.Infarta and not atraido and not is_instance_valid(suspenso_por)

# o poder do jogador: vai correndo até o ponto e só sai depois de ficar lá esse tempo
func atrair(lugar: Vector2, tempo: float) -> void:
	sair_do_ponto()
	indo_comer = null
	direcao_correr = Vector2.ZERO
	atraido = true
	ponto_atraido = lugar
	tempo_preso = tempo
	agent.target_position = lugar

func soltar_atracao() -> void:
	atraido = false
	escolher_atividade()

# o medo volta pro começo e a sanidade enche (fim do tutorial). quem já está fugindo ou infartando segue
func zerar_medo() -> void:
	nivel_medo = 1
	barra_susto = 0.0
	sanidade = sanidade_maxima
	repeticoes.clear()
	if assustado():
		current_estado = Estado.Normal

func processar_atraido(delta: float) -> void:
	if not agent.is_navigation_finished():
		tempo_correndo = maxf(tempo_correndo, 0.1)
		mover_npc(delta)
		return
	# freia na hora e fica em cima do ponto: correndo, a inércia levava ele até 100 px adiante,
	# e o empurrão do morcego também não tira ele daqui
	velocity = Vector2.ZERO
	global_position = global_position.move_toward(ponto_atraido, speed * delta)
	tempo_preso -= delta
	if tempo_preso <= 0.0:
		soltar_atracao()

func pode_ir_comer() -> bool:
	return not atraido and current_estado != Estado.Foge and current_estado != Estado.Infarta and tempo_stun <= 0.0 and direcao_correr == Vector2.ZERO and tempo_correndo <= 0.0 and not is_instance_valid(indo_comer) and not is_instance_valid(suspenso_por)

# sentiu o cheiro da comida da geleia: larga o que estava fazendo e vai até ela
func ir_comer(comida: Node2D) -> void:
	sair_do_ponto()
	indo_comer = comida
	agent.target_position = comida.global_position
	tempo_atividade = 1.0

# ficou tempo demais em cima de outro (House.vigiar_sobreposicao): vai pra outro lugar
func redirecionar() -> bool:
	if current_estado == Estado.Foge or current_estado == Estado.Infarta or tempo_stun > 0.0 or is_instance_valid(suspenso_por):
		return false
	escolher_atividade()
	return true

# levou um susto: se está num cômodo e já não está correndo, sai dele
func fugir_do_comodo() -> void:
	if tempo_correndo <= 0.0 and house.comodo_em(global_position) != "":
		correr_para_outro_comodo(tempo_fuga_comodo)

# sai correndo pra algum outro cômodo. quem já está fugindo da casa continua indo pra saída
func correr_para_outro_comodo(tempo: float) -> void:
	if current_estado == Estado.Infarta or current_estado == Estado.Foge:
		return
	escolher_atividade(true)
	tempo_correndo = tempo

func fugir() -> void:
	if current_estado == Estado.Foge:
		return
	# os inimigos e quem está atraído só vão embora se amanhecer
	if (is_in_group("inimigo") or atraido) and not house.amanheceu:
		return
	atraido = false

	if house.ponto_fuga == null:
		push_error("Ponto de fuga não configurado!")
		return

	current_estado = Estado.Foge
	sair_do_ponto()
	GameManager.som.tocar("socorro", 4.85, 0.8)

	agent.target_position = house.ponto_fuga.global_position

# chegou na saída: sai do jogo sumindo (já não conta como npc pros fantasmas)
func sair_da_festa() -> void:
	if saindo:
		return
	if is_instance_valid(suspenso_por):
		soltar_suspensao()
	saindo = true
	remove_from_group("npc")
	house.pontuar("fuga")
	if marcado:
		house.marcado_fugiu(self)
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.4)
	tween.tween_callback(queue_free)

# marcado pra morrer (objetivo): caveira vermelha balançando em cima da cabeça
func marcar() -> void:
	marcado = true
	marca = Sprite2D.new()
	marca.texture = preload("res://assets/UI/icon_morte.png")
	marca.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	marca.material = SEM_LUZ
	marca.modulate = Color(1, 0.25, 0.25)
	# acima do medidor de medo (o emoji do nível sobe até 20 px do ponto dele)
	altura_marca = topo_desenho - 16.0 - 34.0
	# sem medidor, logo acima da cabeça: o primeiro pixel do desenho, não o topo do quadro (a criança é baixinha)
	var imagem = sprite.sprite_frames.get_frame_texture("andar", 0).get_image()
	var margem = imagem.get_used_rect().position.y if imagem and not imagem.is_empty() else 0
	altura_marca_perto = topo_desenho + margem * escala_sprite.y - 16.0
	marca.scale = Vector2(0.6, 0.6)
	marca.position = Vector2(0, altura_marca_perto)
	marca.z_index = 2
	add_child(marca)

# ---------- infarto ----------
# não tem arte pra isso, então é tudo no código: monitor cardíaco disparando em cima da cabeça,
# tela escurecendo em volta, linha reta, ele cai duro e a alma sobe

# o coração dispara até INFARTO_FIBRILA, treme sem ritmo até INFARTO_PARA e aí para
const INFARTO_FIBRILA = 1.6
const INFARTO_PARA = 2.1
# uma batida no monitor: x = fração da batida, y = altura
const BATIDA = [Vector2(0.0, 0.0), Vector2(0.15, -0.2), Vector2(0.35, 1.0), Vector2(0.55, -0.5), Vector2(0.75, 0.0)]
const DURACAO_BATIDA = 0.1
# quantos segundos de linha cabem no monitor
const JANELA_MONITOR = 1.2
# rachadura do coração partido, de baixo pra cima
const RACHADURA = [Vector2(0.5, 12.0), Vector2(2.0, 7.0), Vector2(-2.0, 2.0)]

var tempo_infarto: float = 0.0
var batidas: Array[float] = []
var proxima_batida: int = 0
# 1 na hora da batida e cai rápido: o desenho e o coraçãozinho pulsam junto
var pulso: float = 0.0
# 0 a 1: as metades do coração partido se afastando
var quebra: float = 0.0

func mata_do_coracao(fantasma: Fantasma) -> bool:
	if fantasma == null:
		return false
	return fantasma.tipo == fraqueza

func infartar() -> void:
	if is_instance_valid(suspenso_por):
		soltar_suspensao()
	current_estado = Estado.Infarta
	atraido = false
	# já não conta como npc: nenhum fantasma mira nele nem assusta mais
	remove_from_group("npc")
	sair_do_ponto()
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	sprite.stop()
	alfa_anel = 0.0
	anel.queue_redraw()
	alfa_medidor = 1.0
	medidor.scale = Vector2(1.5, 1.5)
	if marca:
		marca.hide()

	# batidas cada vez mais perto uma da outra
	var t = 0.1
	var intervalo = 0.4
	while t < INFARTO_FIBRILA:
		batidas.append(t)
		t += intervalo
		intervalo = maxf(intervalo * 0.78, 0.12)

	house.ui.focar(self, 0.22)
	house.camera.tremer(8.0)
	house.camera.chutar(0.1)
	GameManager.hitstop(0.25)
	house.pos.chutar(7.0)
	house.piscar_luzes(global_position, INFARTO_PARA)
	Onomatopeia.soltar("TUM TUM", global_position + Vector2(60, -154), Color(1, 0.3, 0.3))

	var lado = -1.0 if sprite.flip_h else 1.0
	var tween = create_tween()
	# passado o clarão do susto, vai ficando pálido
	tween.tween_interval(0.2)
	tween.tween_property(sprite, "modulate", Color(0.72, 0.76, 0.86), INFARTO_PARA - 0.2)
	tween.tween_callback(parar_coracao)
	# linha reta: tudo parado um instante antes de cair
	tween.tween_interval(0.45)
	# cai duro pra frente (o pivô do desenho é nos pés), quica uma vez e fica
	tween.tween_property(sprite, "rotation", lado * PI / 2.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(bater_no_chao.bind(lado))
	tween.tween_property(sprite, "rotation", lado * PI * 0.42, 0.07).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "rotation", lado * PI / 2.0, 0.1).set_ease(Tween.EASE_IN)
	tween.tween_callback(soltar_alma)
	tween.tween_property(self, "alfa_medidor", 0.0, 0.3)
	tween.tween_interval(0.5)
	tween.tween_callback(house.ui.desfocar)
	tween.tween_interval(0.8)
	tween.tween_property(self, "modulate:a", 0.0, 0.6)
	tween.tween_callback(queue_free)

func processar_infarto(delta: float) -> void:
	tempo_infarto += delta
	while proxima_batida < batidas.size() and tempo_infarto >= batidas[proxima_batida]:
		proxima_batida += 1
		pulso = 1.0
	pulso = move_toward(pulso, 0.0, 5.0 * delta)
	medidor.scale = medidor.scale.lerp(Vector2.ONE, minf(10.0 * delta, 1.0))
	medidor.queue_redraw()
	if tempo_infarto >= INFARTO_PARA:
		return
	# curva pra frente e treme cada vez mais (de pixel em pixel da arte); a cada batida dá um tranco
	var lado = -1.0 if sprite.flip_h else 1.0
	sprite.rotation = lado * 0.15 * tempo_infarto / INFARTO_PARA
	var tremor = 1.0 if tempo_infarto < INFARTO_FIBRILA else 2.0
	sprite.offset.x = roundf(sin(tempo_infarto * 60.0) * tremor)
	sprite.scale = escala_sprite * deformacao * Vector2(1.0 + pulso * 0.08, 1.0 - pulso * 0.05)
	sprite.self_modulate = cor_sprite.lerp(Color(1.6, 1.6, 1.6), pulso)

# linha reta: o coração parte, a tela fecha nele e aparece o letreiro
func parar_coracao() -> void:
	sprite.offset.x = 0.0
	sprite.scale = escala_sprite
	sprite.self_modulate = cor_sprite
	pulso = 0.0
	create_tween().tween_property(self, "quebra", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	house.ui.focar(self, 0.13)
	house.camera.tremer(5.0)
	house.ui.letreiro("INFARTO!", get_global_transform_with_canvas() * Vector2(0, -214))
	GameManager.som.tocar("infarto")

func bater_no_chao(lado: float) -> void:
	house.camera.tremer(6.0)
	house.camera.chutar(0.05)
	GameManager.hitstop(0.08)
	house.pos.chutar(4.0)
	Onomatopeia.soltar("PLOFT!", global_position + Vector2(lado * 50.0, -54.0), Color(0.85, 0.85, 0.9), 4.0)
	var poeira = Fantasma.FUMACA.instantiate()
	poeira.position = get_parent().to_local(global_position + Vector2(lado * 40.0, -19.0))
	get_parent().add_child(poeira)
	# a recompensa sai do corpo caído: a moeda de morte e as de susto
	GameManager.sustos += 1 + bonus_infarto
	GameManager.moedas_morte += 1
	GameManager.mortes += 1
	house.registrar_morte(self)
	house.ui.ganhar_moedas(get_global_transform_with_canvas() * Vector2(lado * 40.0, -44.0), 1 + bonus_infarto, 1)

# a alma sai do corpo: o mesmo desenho em branco, meio transparente, subindo e balançando
func soltar_alma() -> void:
	var alma = Sprite2D.new()
	alma.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	alma.offset = Vector2(0.0, sprite.offset.y)
	alma.flip_h = sprite.flip_h
	alma.scale = escala_sprite
	alma.position = sprite.position
	alma.z_index = 1
	alma.material = ShaderMaterial.new()
	alma.material.shader = ALMA
	alma.modulate.a = 0.0
	add_child(alma)
	var tween = alma.create_tween().set_parallel()
	tween.tween_property(alma, "position:y", alma.position.y - 110.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(alma, "modulate:a", 0.7, 0.3)
	tween.tween_property(alma, "modulate:a", 0.0, 0.9).set_delay(0.7)
	var balanco = alma.create_tween().set_loops(2)
	balanco.tween_property(alma, "position:x", 8.0, 0.4).set_trans(Tween.TRANS_SINE)
	balanco.tween_property(alma, "position:x", -8.0, 0.4).set_trans(Tween.TRANS_SINE)

# monitor cardíaco no lugar do medidor de medo: a linha com as batidas passando e o coraçãozinho do lado
func desenhar_monitor() -> void:
	var a = alfa_medidor
	var tela = Rect2(-22, -14, 56, 24)
	medidor.draw_rect(tela.grow(1.0), Color(0, 0, 0, a))
	medidor.draw_rect(tela, Color(0.1, 0.1, 0.1, a))
	var meio = tela.get_center().y
	var inicio = tempo_infarto - JANELA_MONITOR
	var linha = PackedVector2Array([Vector2(tela.position.x, meio)])
	for b in batidas:
		for p in BATIDA:
			var quando = b + p.x * DURACAO_BATIDA
			if quando > inicio and quando < tempo_infarto:
				linha.append(Vector2(tela.position.x + (quando - inicio) / JANELA_MONITOR * tela.size.x, meio - p.y * 9.0))
	# fibrilação: tremido sem ritmo nenhum
	var t = maxf(INFARTO_FIBRILA, inicio)
	while t < minf(INFARTO_PARA, tempo_infarto):
		var x = tela.position.x + (t - inicio) / JANELA_MONITOR * tela.size.x
		linha.append(Vector2(x, meio - (sin(t * 47.0) * 0.4 + sin(t * 113.0) * 0.3) * 9.0))
		t += JANELA_MONITOR / tela.size.x
	linha.append(Vector2(tela.end.x, meio))
	for i in linha.size():
		linha[i] = linha[i].round()
	medidor.draw_polyline(linha, Color(1, 1, 1, a), 2.0)
	desenhar_coracao(Vector2(tela.position.x - 10.0, meio), a)

func desenhar_coracao(centro: Vector2, a: float) -> void:
	var cor = Color(0.85, 0.12, 0.16).lerp(Color.WHITE, pulso * 0.4) if quebra == 0.0 else Color(0.4, 0.4, 0.4)
	cor.a = a
	var tamanho = 0.4 * (1.0 + pulso * 0.4)
	var metades = []
	for lado in [-1.0, 1.0]:
		var pontos = PackedVector2Array()
		var lugar = centro + Vector2(lado * quebra * 3.0, quebra * 2.0)
		for p in metade_coracao(lado):
			pontos.append(lugar + p.rotated(lado * quebra * 0.3) * tamanho)
		metades.append(pontos)
	# borda preta: o mesmo desenho 1 px pra cada lado, por baixo das duas metades
	for pontos in metades:
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			medidor.draw_colored_polygon(Transform2D(0.0, d) * pontos, Color(0, 0, 0, a))
	for pontos in metades:
		medidor.draw_colored_polygon(pontos, cor)

# metade do coração (x = 16 sen³t), fechando pela rachadura no meio; as duas metades se encaixam
func metade_coracao(lado: float) -> PackedVector2Array:
	var pontos = PackedVector2Array()
	for i in 13:
		var t = PI * i / 12.0
		pontos.append(Vector2(lado * 16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))))
	for p in RACHADURA:
		pontos.append(p)
	return pontos
