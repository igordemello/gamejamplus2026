extends Fantasma

@export var duracao_musica: float = 8.0
# quanto os sustos no cômodo ficam mais fortes enquanto a música toca (a House lê isso)
@export var intensidade_musica: float = 1.5
# segundos entre uma nota e outra subindo em volta dele
@export var intervalo_notas: float = 0.25
@export var duracao_nota: float = 1.4
# as imagens das notas (cada uma sorteia uma) e quanto elas aparecem: bem fracas, pra não poluir
@export var texturas_notas: Array[Texture2D] = [preload("res://assets/UI/NoteParticle0.png"), preload("res://assets/UI/NoteParticle1.png")]
@export var opacidade_notas: float = 0.35

@export var raio_balao: float = 250.0
@export var medo_balao: int = 43

# Contar uma piada: aproxima-se do fantasma escolhido e aumenta seus sustos.
@export var multiplicador_piada: float = 1.5
@export var duracao_piada: float = 40.0
@export var velocidade_piada: float = 220.0
@export var distancia_piada: float = 90.0
@export var tempo_max_piada: float = 30.0
# tempo em que a piadoca vai e volta depois de entregar o bônus
@export var duracao_animacao_piada: float = 1.3

# quadro em que a cabeça estoura na folha nova do balão
const QUADRO_ESTOURO_BALAO = 15

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var notas: Node2D = $notas
# o arquivo e o volume vêm do som.gd
@onready var musica: AudioStreamPlayer2D = $musica
@onready var altura_sprite: float = sprite.position.y

# cômodo onde a música está tocando
var comodo_musica: String = ""
var tempo_musica: float = 0.0
var tempo_balanco: float = 0.0
var proxima_nota: float = 0.0
# cada nota é [posição, idade, textura]
var lista_notas: Array = []
var alvo: Npc
var som_inflando: AudioStreamPlayer
var alvo_piada: Fantasma
var indo_contar_piada: bool = false
var tempo_aproximacao: float = 0.0
var tempo_animacao_piada: float = 0.0

func _ready() -> void:
	escala_sprite = sprite.scale
	sprite.frame_changed.connect(_on_quadro_mudou)
	sprite.animation_finished.connect(sprite.play.bind("parado"))
	notas.draw.connect(_desenhar_notas)
	notas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func area_de(acao: Acao) -> Dictionary:
	match acao.metodo:
		&"musica_de_circo":
			return area_comodo()
		&"contar_piada":
			return {}
	return area_raio(raio_balao)

func ocupado() -> bool:
	return sprite.animation == &"balao" or indo_contar_piada

func _process(delta: float) -> void:
	super(delta)
	# flutua devagar; com música, dança de um lado pro outro; passeando, balança como o zumbi
	tempo_balanco += delta
	sprite.position.y = altura_sprite + roundf(sin(tempo_balanco * 2.5) * 3.0)
	var giro = 0.0
	if tempo_musica > 0.0:
		giro = sin(tempo_balanco * 9.0) * 0.15
	elif indo_contar_piada or destino_passeio != Vector2.INF:
		giro = sin(tempo_balanco * 5.0) * 0.12
	sprite.rotation = lerpf(sprite.rotation, giro, minf(10.0 * delta, 1.0))

	if tempo_animacao_piada > 0.0:
		tempo_animacao_piada = maxf(tempo_animacao_piada - delta, 0.0)
		if tempo_animacao_piada == 0.0 and sprite.animation == &"piadoca":
			sprite.play("parado")

	if tempo_musica > 0.0:
		tempo_musica -= delta
		proxima_nota -= delta
		if proxima_nota <= 0.0:
			proxima_nota = intervalo_notas
			# dos lados, pra não tampar a cara dele
			lista_notas.append([Vector2(randf_range(40.0, 130.0) * [-1, 1].pick_random(), randf_range(-110.0, 10.0)), 0.0, texturas_notas.pick_random()])
		if tempo_musica <= 0.0:
			remove_from_group("musica")
			create_tween().set_ignore_time_scale().tween_property(musica, "volume_linear", 0.001, 0.4).finished.connect(musica.stop)

	for nota in lista_notas:
		nota[1] += delta
	lista_notas = lista_notas.filter(func(nota): return nota[1] < duracao_nota)
	notas.queue_redraw()

# música de circo no cômodo dele: todo susto lá dentro fica mais forte por um tempo
func musica_de_circo() -> bool:
	if indo_contar_piada:
		return false
	comodo_musica = GameManager.house.comodo_em(global_position)
	tempo_musica = duracao_musica
	proxima_nota = 0.0
	add_to_group("musica")
	musica.play(GameManager.som.preparar(musica, "musica_palhaco"))
	onomatopeia("LA LA LA", Color(1, 0.8, 0.4))
	return true

# a cabeça incha até virar aquela boca enorme e assusta quem está mais perto
func balao() -> bool:
	if ocupado():
		return false
	var npc = npc_mais_perto()
	if npc == null or global_position.distance_to(npc.global_position) > raio_balao:
		return false
	alvo = npc
	tempo_animacao_piada = 0.0
	sprite.play("balao")
	som_inflando = GameManager.som.tocar("balao_inflando")
	return true

# o susto sai no quadro em que a cabeça estoura, antes da sequência de restos no chão
func _on_quadro_mudou() -> void:
	if sprite.animation != &"balao" or sprite.frame != QUADRO_ESTOURO_BALAO:
		return
	if is_instance_valid(alvo):
		onomatopeia("POP!", Color(1, 0.45, 0.55))
		alvo.tomar_susto("balao", medo_balao, self)
	alvo = null
	GameManager.som.parar(som_inflando, 0.05)
	GameManager.som.tocar("balao_estourando")
	GameManager.house.camera.tremer(5.0)
	var tween = create_tween()
	tween.tween_property(sprite, "scale", escala_sprite * 1.3, 0.06)
	tween.tween_property(sprite, "scale", escala_sprite, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# notas subindo, balançando e sumindo, em 2x e em pixel inteiro (o nó tem filtro nearest)
func _desenhar_notas() -> void:
	for nota in lista_notas:
		var textura: Texture2D = nota[2]
		if textura == null:
			continue
		var vida = nota[1] / duracao_nota
		var alfa = minf(vida * 5.0, 1.0) * (1.0 - vida) * opacidade_notas
		var p = (nota[0] + Vector2(sin(nota[1] * 6.0) * 6.0, -vida * 50.0)).round()
		var tamanho = textura.get_size() * 2.0
		notas.draw_texture_rect(textura, Rect2(p - tamanho / 2.0, tamanho), false, Color(1, 1, 1, alfa))

# ---------- Contar uma piada

func mira_valida(acao: Acao, onde: Vector2) -> bool:
	if acao.metodo == &"contar_piada":
		return not ocupado_agora() and alvo_da_piada(onde) != null
	return super(acao, onde)

# Seleciona o outro fantasma cujo desenho está mais perto do clique.
func alvo_da_piada(onde: Vector2) -> Fantasma:
	var escolhido: Fantasma
	var distancia = INF
	for fantasma in get_tree().get_nodes_in_group("fantasma"):
		if fantasma == self or not fantasma.contem_ponto(onde):
			continue
		var d = fantasma.centro_desenho().distance_to(onde)
		if d < distancia:
			escolhido = fantasma
			distancia = d
	return escolhido

func contar_piada(onde: Vector2) -> bool:
	if ocupado_agora():
		return false
	alvo_piada = alvo_da_piada(onde)
	if alvo_piada == null:
		return false
	indo_contar_piada = true
	tempo_aproximacao = 0.0
	destino_passeio = Vector2.INF
	caminho.clear()
	return true

func _physics_process(delta: float) -> void:
	if not indo_contar_piada:
		return
	if not is_instance_valid(alvo_piada) or not alvo_piada.is_in_group("fantasma"):
		cancelar_piada()
		return
	tempo_aproximacao += delta
	if tempo_aproximacao >= tempo_max_piada:
		cancelar_piada()
		negar()
		return

	# A recarga começa a valer quando a piada realmente é contada.
	segurar_recarga(&"contar_piada")
	var pos_alvo = alvo_piada.global_position
	if not alvo_piada.sumindo and global_position.distance_to(pos_alvo) <= distancia_piada and ve(pos_alvo):
		concluir_piada()
		return

	# Para o passeio do alvo enquanto se aproxima. A camada externa permite alcançar o zumbi na grama.
	alvo_piada.esperar_inimigo()
	var destino = NavigationServer2D.map_get_closest_point(get_world_2d().navigation_map, pos_alvo)
	andar_pelo_caminho(destino, velocidade_piada * delta, 3)

func concluir_piada() -> void:
	sprite.play("piadoca")
	tempo_animacao_piada = duracao_animacao_piada
	onomatopeia("HA HA HA!", Color(1, 0.8, 0.4))
	alvo_piada.receber_buff_piada(multiplicador_piada, duracao_piada)
	var acima = alvo_piada.rotulo_buff_piada.get_global_rect().get_center() - Vector2(0, 42.0)
	Onomatopeia.soltar("BUFF!", acima, Color(0.5, 1.0, 0.65), 2.5)
	alvo_piada.piscar(2, 0.08)
	segurar_recarga(&"contar_piada")
	encerrar_aproximacao()
	pulinho()

func encerrar_aproximacao() -> void:
	alvo_piada = null
	indo_contar_piada = false
	caminho.clear()

func cancelar_piada() -> void:
	encerrar_aproximacao()
	liberar_recarga(&"contar_piada")

func congelar(sim: bool) -> void:
	if sim and indo_contar_piada:
		cancelar_piada()
	super(sim)
