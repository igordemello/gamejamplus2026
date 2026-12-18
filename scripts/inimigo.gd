extends Npc
class_name Inimigo

# quem a festa chama quando começa a morrer gente (House.inimigos): entra pela porta, não foge (só sai
# infartado ou se amanhecer) e tem uma habilidade que usa sozinho: com a recarga zerada procura um alvo,
# vai até ele, se prepara (o aviso pro jogador: o alvo fica na mira) e solta. a recarga fica no selo
# em cima da cabeça. cada inimigo (policial.gd, padre.gd, cientista.gd) diz o alvo, o preparo e o golpe

# gerar_som, pros sons que ainda não têm arquivo
const SOM = preload("res://scripts/interruptor.gd")
const BRILHO = preload("res://assets/brilho.tres")
const AURA = preload("res://assets/aura_inimigo.gdshader")
# todo inimigo tem o mesmo contorno vermelho fraquinho
const COR_INIMIGO = Color(0.85, 0.12, 0.12)

@export var cor_aura: Color = Color(0.4, 0.6, 1.0)
@export var recarga: float = 50.0
# a primeira vez espera isso depois de entrar (dá tempo de ver quem chegou)
@export var espera_inicial: float = 15.0
# solta a habilidade a essa distância do alvo
@export var alcance: float = 150.0
# parado se preparando antes de soltar. um susto que faz ele correr cancela
@export var preparo: float = 0.8
# não chegou no alvo nesse tempo: desiste e tenta de novo daqui a pouco
@export var tempo_max_cacando: float = 12.0
@export var letreiro: String = ""
@export var grito_chegada: String = ""
# a luz da porta pisca nessas cores quando ele chega
@export var cores_chegada: Array[Color] = []
# o ícone da habilidade no selo, em tamanho real e centralizado; vazio, usa o icone() em pixels
@export var textura_icone: Texture2D

var restante: float = 0.0
var alvo: Node2D
# >= 0: parado se preparando, contando até preparo
var preparando: float = -1.0
# a habilidade ainda está acontecendo (o cientista sugando): não caça
var usando: bool = false
var tempo_cacando: float = 0.0
# efeitos em tempo real: tranco do selo e tudo que pulsa
var soco: float = 0.0
var tempo_fx: float = 0.0
# some junto quando ele infarta
var alfa: float = 1.0
# estica no preparo, amassa ao soltar
var tween_pose: Tween

# brilho no chão, contorno na cor dele, luz, selo da recarga e o que fica por cima (mira, raios, faíscas)
var aura: Node2D
var silhueta: AnimatedSprite2D
var luz_aura: PointLight2D
var selo: Node2D
var acima: Node2D

func _ready() -> void:
	add_to_group("inimigo")
	restante = espera_inicial
	super()
	aura = Node2D.new()
	aura.position = Vector2(0, altura_sprite)
	aura.material = BRILHO
	aura.draw.connect(_desenhar_aura)
	add_child(aura)
	move_child(aura, 1)
	silhueta = AnimatedSprite2D.new()
	silhueta.sprite_frames = sprite.sprite_frames
	silhueta.texture_filter = sprite.texture_filter
	silhueta.material = ShaderMaterial.new()
	silhueta.material.shader = AURA
	add_child(silhueta)
	luz_aura = PointLight2D.new()
	luz_aura.texture = preload("res://assets/luz.tres")
	luz_aura.color = cor_aura
	luz_aura.texture_scale = 0.8
	luz_aura.position = Vector2(0, -40)
	add_child(luz_aura)
	selo = Node2D.new()
	selo.z_index = 2
	selo.material = SEM_LUZ
	selo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	selo.position = Vector2(0, topo_desenho - 54.0)
	selo.draw.connect(_desenhar_selo)
	add_child(selo)
	acima = Node2D.new()
	acima.z_index = 2
	acima.material = BRILHO
	acima.draw.connect(_desenhar_acima)
	add_child(acima)

func _process(delta: float) -> void:
	super(delta)
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	tempo_fx += real
	soco = move_toward(soco, 0.0, 4.0 * real)
	alfa = move_toward(alfa, 0.0 if current_estado == Estado.Infarta else 1.0, 2.0 * real)
	# o contorno copia o quadro do desenho
	silhueta.animation = sprite.animation
	silhueta.frame = sprite.frame
	silhueta.flip_h = sprite.flip_h
	silhueta.offset = sprite.offset
	silhueta.transform = sprite.transform
	silhueta.visible = escala_cabeca_suspensa <= 1.0
	var prep = clampf(preparando / preparo, 0.0, 1.0) if preparando >= 0.0 else 0.0
	silhueta.material.set_shader_parameter("cor", COR_INIMIGO.lerp(Color.WHITE, prep * (0.5 + 0.5 * sin(tempo_fx * 30.0))))
	silhueta.material.set_shader_parameter("forca", (0.45 + 0.1 * sin(tempo_fx * 2.0) + prep) * alfa)
	luz_aura.energy = (0.15 + 0.05 * sin(tempo_fx * 1.6) + prep * 0.8 + soco) * alfa
	# pronto pra usar, o selo boia
	selo.position.y = topo_desenho - 54.0 - altura_suspensao - altura_extra_cabeca + (roundf(sin(tempo_fx * 2.5) * 1.5) if restante <= 0.0 else 0.0)
	# se preparando, olha pro alvo
	if preparando >= 0.0 and is_instance_valid(alvo) and absf(alvo.global_position.x - global_position.x) > 8.0:
		sprite.flip_h = alvo.global_position.x < global_position.x
	aura.queue_redraw()
	selo.queue_redraw()
	acima.queue_redraw()

func _physics_process(delta: float) -> void:
	super(delta)
	if not navigation_ready or current_estado == Estado.Infarta or current_estado == Estado.Foge:
		return
	restante = maxf(restante - delta, 0.0)
	# usando, fica parado onde está
	if usando:
		tempo_atividade = maxf(tempo_atividade, 0.5)
		return
	if restante > 0.0:
		return
	# atraído pelo ímã, atordoado ou correndo de um susto: não caça, e perde o preparo
	if atraido or tempo_stun > 0.0 or tempo_correndo > 0.0 or direcao_correr != Vector2.ZERO or is_instance_valid(suspenso_por):
		desistir()
		return
	if not alvo_valido(alvo):
		desistir()
		alvo = procurar_alvo()
		tempo_cacando = 0.0
		if alvo == null:
			return
	# caçando: nada de ponto da festa, e o alvo fica parado esperando ele chegar
	sair_do_ponto()
	alvo.esperar_inimigo()
	tempo_atividade = 1.0
	tempo_cacando += delta
	var perto = global_position.distance_to(alvo.global_position) <= alcance and GameManager.house.linha_livre(global_position, alvo.global_position)
	if preparando >= 0.0:
		preparando += delta
		if preparando >= preparo:
			preparando = -1.0
			if perto and usar(alvo):
				restante = recarga
				soco = 1.0
				tranco()
			else:
				pose(Vector2.ONE, 0.1)
			alvo = null
	elif perto:
		comecar_preparo()
	elif tempo_cacando > tempo_max_cacando:
		alvo = null
		restante = 5.0
	elif agent.target_position.distance_to(alvo.global_position) > 16.0:
		agent.target_position = alvo.global_position

# para seco, estica pra cima (o "segura que lá vem") e dá o aviso
func comecar_preparo() -> void:
	preparando = 0.0
	agent.target_position = global_position
	velocity = Vector2.ZERO
	soco = 1.0
	pose(Vector2(0.88, 1.14), preparo * 0.6)
	preparar()

func desistir() -> void:
	if preparando >= 0.0:
		pose(Vector2.ONE, 0.1)
	preparando = -1.0
	alvo = null

func pose(deformada: Vector2, tempo: float) -> Tween:
	if tween_pose:
		tween_pose.kill()
	tween_pose = create_tween()
	tween_pose.tween_property(self, "deformacao", deformada, tempo).set_trans(Tween.TRANS_SINE)
	return tween_pose

# soltou: amassa e volta quicando
func tranco(forca: float = 1.0) -> void:
	pose(Vector2(1.0 + 0.3 * forca, 1.0 - 0.25 * forca), 0.05).tween_property(self, "deformacao", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# cada inimigo: quem ele quer, se o alvo ainda vale, o aviso e o golpe (devolve false se não deu)
func procurar_alvo() -> Node2D:
	return null

func alvo_valido(quem: Node2D) -> bool:
	return is_instance_valid(quem)

func preparar() -> void:
	pass

func usar(_quem: Node2D) -> bool:
	return false

# o ícone do selo, em pixels ("#" aceso)
func icone() -> Array:
	return []

func som_de_chegada() -> void:
	pass

# o fantasma solto mais perto que dá pra alcançar (o zumbi lá no meio da grama, não)
func fantasma_mais_perto() -> Node2D:
	var melhor: Node2D = null
	for fantasma in get_tree().get_nodes_in_group("fantasma"):
		if not alvo_valido(fantasma):
			continue
		if house.ponto_na_casa(fantasma.global_position).distance_to(fantasma.global_position) > alcance * 0.8:
			continue
		if melhor == null or global_position.distance_to(fantasma.global_position) < global_position.distance_to(melhor.global_position):
			melhor = fantasma
	return melhor

func fantasma_livre(quem: Node2D) -> bool:
	return is_instance_valid(quem) and quem.is_in_group("fantasma") and not quem.ocupado_agora()

# meio do desenho de um npc ou fantasma (os dois têm o AnimatedSprite2D)
static func centro_de(quem: Node2D) -> Vector2:
	var desenho: AnimatedSprite2D = quem.get_node("AnimatedSprite2D")
	return desenho.global_position + desenho.offset * desenho.global_scale

# de onde sai o que ele joga: a mão, do lado que ele olha
func mao() -> Vector2:
	return centro_de(self) + Vector2(-14.0 if sprite.flip_h else 14.0, 6.0)

# som gerado no código, até ter o arquivo (fica na casa: pausa com o jogo)
func tocar_gerado(som: AudioStream, volume: float = -10.0, tom: float = 1.0) -> void:
	var player = AudioStreamPlayer.new()
	player.stream = som
	player.volume_db = volume
	player.pitch_scale = tom
	house.add_child(player)
	player.play()
	player.finished.connect(player.queue_free)

# entrou pela porta: letreiro, a luz da porta piscando nas cores dele, e vai olhar onde foi a última morte
func chegar() -> void:
	var porta = house.ponto_fuga.global_position
	house.ui.letreiro(letreiro, get_viewport().get_visible_rect().size * Vector2(0.42, 0.3))
	Onomatopeia.soltar(grito_chegada, porta + Vector2(0, -110), cor_aura.lerp(Color.WHITE, 0.3))
	house.camera.tremer(4.0)
	house.camera.lembrar_de(porta)
	som_de_chegada()
	if not cores_chegada.is_empty():
		var luz = PointLight2D.new()
		luz.texture = preload("res://assets/luz.tres")
		luz.texture_scale = 3.0
		luz.energy = 1.6
		luz.position = house.to_local(porta) + Vector2(0, -80)
		house.add_child(luz)
		var pisca = luz.create_tween().set_loops(10)
		for cor in cores_chegada:
			pisca.tween_callback(func(): luz.color = cor)
			pisca.tween_interval(0.6 / cores_chegada.size())
		pisca.finished.connect(luz.queue_free)
	while not navigation_ready:
		await get_tree().physics_frame
	# chamado pelo Remote do editor não tem morte: aí vai direto pra festa
	if house.ultima_morte == Vector2.ZERO:
		tempo_atividade = 0.0
		return
	agent.target_position = house.ultima_morte
	tempo_atividade = 6.0

# ---------- desenho

# brilho fraquinho no chão em volta dos pés, respirando devagar
func _desenhar_aura() -> void:
	var respira = 1.0 + 0.06 * sin(tempo_fx * 1.6)
	aura.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	for i in 2:
		aura.draw_circle(Vector2.ZERO, (12.0 + i * 6.0) * respira, Color(COR_INIMIGO, 0.05 * alfa))

# o selo em cima da cabeça: o ícone da habilidade e o anel da recarga. se preparando, pisca
func _desenhar_selo() -> void:
	if alfa <= 0.01:
		return
	var pronto = restante <= 0.0
	var prep = preparando >= 0.0
	var raio = 13.0 * (1.0 + 0.5 * soco + (0.12 * absf(sin(tempo_fx * 14.0)) if prep else 0.0))
	selo.draw_circle(Vector2.ZERO, raio + 2.0, Color(0, 0, 0, alfa))
	selo.draw_circle(Vector2.ZERO, raio, Color(0.05, 0.04, 0.06, alfa))
	var cheio = 1.0 - clampf(restante / recarga, 0.0, 1.0)
	selo.draw_arc(Vector2.ZERO, raio - 2.0, 0.0, TAU, 32, Color(1, 1, 1, 0.12 * alfa), 3.0)
	var cor_anel = Color.WHITE if prep and fmod(tempo_fx, 0.12) < 0.06 else cor_aura
	selo.draw_arc(Vector2.ZERO, raio - 2.0, -PI / 2.0, -PI / 2.0 + TAU * cheio, 32, Color(cor_anel, alfa), 3.0)
	if textura_icone:
		var tam = textura_icone.get_size()
		var tinta = Color(1, 1, 1, alfa) if pronto else Color(0.45, 0.45, 0.5, alfa)
		selo.draw_texture_rect(textura_icone, Rect2(-tam / 2.0, tam), false, tinta)
		return
	var desenho = icone()
	if desenho.is_empty():
		return
	var px = 2.0
	var canto = -Vector2(desenho[0].length(), desenho.size()) * px / 2.0
	var cor_icone = Color(PAPEL, alfa) if pronto else Color(0.45, 0.45, 0.5, alfa)
	for y in desenho.size():
		for x in desenho[y].length():
			if desenho[y][x] == "#":
				selo.draw_rect(Rect2(canto + Vector2(x, y) * px, Vector2(px, px)), cor_icone)

# por cima de todo mundo: as faíscas da aura subindo e a mira no alvo
func _desenhar_acima() -> void:
	if alfa <= 0.01:
		return
	for i in 3:
		var fase = fmod(tempo_fx * 0.35 + i / 3.0, 1.0)
		var x = sin(i * 2.4) * 16.0 + sin(tempo_fx * 1.7 + i) * 4.0
		var ponto = Vector2(x, altura_sprite - 6.0 - fase * 90.0).round()
		acima.draw_rect(Rect2(ponto - Vector2(1, 1), Vector2(2, 2)), Color(COR_INIMIGO, sin(fase * PI) * 0.35 * alfa))
	if is_instance_valid(alvo) and current_estado != Estado.Infarta:
		desenhar_mira(centro_de(alvo) - global_position)

# cantoneiras girando em volta do alvo: fracas enquanto ele vai até lá, fechando e piscando no preparo
func desenhar_mira(centro: Vector2) -> void:
	var prep = clampf(preparando / preparo, 0.0, 1.0) if preparando >= 0.0 else 0.0
	var raio = lerpf(46.0, 30.0, prep)
	var giro = tempo_fx * (0.8 + prep * 5.0)
	var forca = 0.35 if preparando < 0.0 else (0.6 + 0.4 * absf(sin(tempo_fx * 18.0)))
	var cor = Color(cor_aura.lerp(Color.WHITE, prep * 0.5), forca * alfa)
	for i in 4:
		var angulo = giro + TAU * i / 4.0
		acima.draw_arc(centro, raio, angulo - 0.3, angulo + 0.3, 8, cor, 3.0)
		var fora = Vector2.from_angle(angulo)
		acima.draw_line(centro + fora * (raio - 6.0), centro + fora * (raio + 6.0), cor, 3.0)
