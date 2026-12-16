extends Fantasma

# Pessoa Possuída: anda pela casa como gente. esfaqueia pelas costas, troca de corpo com um convidado
# por um tempo e sai correndo e cantando pela casa (depois fica parada, cansada).
# nasce em cima de um convidado com a sanidade baixa: o corpo dele vira o dela (sanidade_possuir)

const COR = Color(0.95, 0.3, 0.35)
const PAPEL = Color(0.86, 0.84, 0.76)

enum Etapa { Livre, IndoAtacar, Atacando, IndoConversar, Conversando, Cantando }

@export var velocidade: float = 140.0
# não chegou no alvo nesse tempo: desiste e a recarga volta
@export var tempo_max_indo: float = 10.0

# Atacar: o medo das facadas somadas (são três) e o de quem vê, no mesmo cômodo
@export var medo_ataque: int = 66
@export var medo_testemunha: int = 24
@export var raio_testemunha: float = 260.0
@export var distancia_facada: float = 30.0
# quadros da animação "ataque" com a faca esticada: cada um é uma facada
@export var quadros_facada: Array[int] = [8, 11, 14]

# Manipular
@export var distancia_conversa: float = 44.0
@export var tempo_conversa: float = 2.0
@export var duracao_possessao: float = 20.0
# quem passa perto do corpo dela caído se assusta (uma vez cada)
@export var medo_corpo: int = 30
@export var raio_corpo: float = 80.0

# Cantar: corre por alguns cômodos e assusta todo mundo de cada um (uma vez cada)
@export var velocidade_cantar: float = 330.0
@export var comodos_cantar: int = 4
@export var tempo_max_cantar: float = 14.0
@export var medo_cantar: int = 36
# no corredor, que não é cômodo, pega quem estiver nesse raio
@export var raio_cantar: float = 160.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var escala_desenho: Vector2 = sprite.scale

var etapa: Etapa = Etapa.Livre
var alvo: Npc
var tempo_etapa: float = 0.0
var facadas: int = 0
var ultima_posicao: Vector2
# quanto tempo está sem sair do lugar (ela anda no _physics_process: um quadro sem física não é parar)
var parada: float = 0.0
var tempo_total: float = 0.0
var proxima_fala: float = 0.0
# Manipular: o convidado em que ela está e o corpo dela caído
var hospedeiro: Npc
var corpo: Sprite2D
var tempo_possessao: float = 0.0
var assustados_corpo: Dictionary = {}
# Cantar
var destinos: Array[Vector2] = []
var cantados: Dictionary = {}
var descanso: float = 0.0
# descansando ela bufa: quantos pixels o desenho estica e a velocidade (os convidados: 4 e 2)
@export var pixels_bufo: int = 10
@export var velocidade_bufo: float = 6.0
var tempo_bufo: float = 0.0
var bufando: bool = false

func _ready() -> void:
	sprite.frame_changed.connect(_on_quadro_mudou)
	sprite.animation_finished.connect(_on_animacao_acabou)
	ultima_posicao = global_position
	# colocada em cima de um convidado: ele some e ela fica no lugar. conta como morte
	# (contador, marcado, inimigos chegando), sem os sustos que o infarto dá
	if is_instance_valid(possuido) and possuido.is_in_group("npc"):
		possuido.remove_from_group("npc")
		possuido.sair_do_ponto()
		GameManager.mortes += 1
		GameManager.house.registrar_morte(possuido)
		var some = possuido.create_tween()
		some.tween_property(possuido, "modulate:a", 0.0, 0.15)
		some.tween_callback(possuido.queue_free)
		onomatopeia("POSSUIDA!", COR)
	possuido = null

func _process(delta: float) -> void:
	super(delta)
	tempo_total += delta
	if hospedeiro:
		possessao(delta)
	if descanso > 0.0:
		descansar(delta)
	falar(delta)
	animar(delta)

func _physics_process(delta: float) -> void:
	match etapa:
		Etapa.IndoAtacar, Etapa.IndoConversar:
			ir_ate_alvo(delta)
		Etapa.Conversando:
			conversar(delta)
		Etapa.Cantando:
			correr_cantando(delta)

func ocupado() -> bool:
	return etapa != Etapa.Livre

# descansando não passeia
func passear(delta: float) -> void:
	if descanso <= 0.0:
		super(delta)

# pra onde ela olha: 1 direita, -1 esquerda (o desenho é virado pra esquerda, ao contrário dos convidados)
func frente() -> float:
	return 1.0 if sprite.flip_h else -1.0

func virar_para(direcao: Vector2) -> void:
	if absf(direcao.x) > 0.1:
		sprite.flip_h = direcao.x > 0.0

# andando toca "andar" (cantando, acelerado e se sacudindo); parada fica no primeiro quadro; cansada, curvada
func animar(delta: float) -> void:
	var giro = 0.0
	if etapa == Etapa.Cantando:
		giro = sin(tempo_total * 18.0) * 0.25
	elif descanso > 0.0:
		giro = frente() * 0.2
	sprite.rotation = lerpf(sprite.rotation, giro, minf(12.0 * delta, 1.0))
	if sprite.animation == &"ataque":
		ultima_posicao = global_position
		return
	if global_position.distance_to(ultima_posicao) > 0.1:
		virar_para(ultima_posicao.direction_to(global_position))
		parada = 0.0
	else:
		parada += delta
	ultima_posicao = global_position
	if parada < 0.1:
		sprite.play("andar")
		sprite.speed_scale = 3.0 if etapa == Etapa.Cantando else 1.0
	else:
		sprite.stop()
	if descanso > 0.0:
		bufar(delta)
	elif bufando:
		bufando = false
		sprite.scale = escala_desenho

# cansada: bufa, o peito sobe e desce como o respirar dos convidados, só que bem mais forte.
# cresce em pixel inteiro (escala quebrada em pixel art pisca); o pivô fica nos pés
func bufar(delta: float) -> void:
	bufando = true
	tempo_bufo += delta * velocidade_bufo
	# puxa o ar devagar e solta de uma vez
	var pixels = roundf(pow((sin(tempo_bufo) + 1.0) / 2.0, 2.0) * pixels_bufo)
	var altura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_height()
	sprite.scale = Vector2(escala_desenho.x, escala_desenho.y + pixels / altura)

func falar(delta: float) -> void:
	proxima_fala -= delta
	if proxima_fala > 0.0:
		return
	if etapa == Etapa.Cantando:
		proxima_fala = 1.0
		onomatopeia(["LA LA LA!", "LALALAAA!", "LA LA LAAA!"].pick_random(), COR)
	elif descanso > 0.0:
		proxima_fala = 3.0
		onomatopeia("UF... UF...", PAPEL)

func alvo_ok() -> bool:
	return is_instance_valid(alvo) and alvo.is_in_group("npc")

# o convidado mais perto, na casa toda. pra possuir, só quem não é inimigo nem está indo embora
func mais_perto(so_possuiveis: bool = false) -> Npc:
	var melhor: Npc = null
	for npc in get_tree().get_nodes_in_group("npc"):
		if so_possuiveis and not (npc.pode_ser_atraido() and not npc.is_in_group("inimigo")):
			continue
		if (melhor == null or global_position.distance_to(npc.global_position) < global_position.distance_to(melhor.global_position)):
			melhor = npc
	return melhor

func comecar(nova: Etapa) -> void:
	etapa = nova
	tempo_etapa = 0.0

func terminar_acao() -> void:
	etapa = Etapa.Livre
	alvo = null
	tempo_etapa = 0.0

# não chegou: a recarga não conta
func desistir() -> void:
	liberar_recarga(&"atacar" if etapa == Etapa.IndoAtacar else &"manipular")
	terminar_acao()

# ---------- Atacar
func atacar() -> bool:
	if ocupado():
		return false
	alvo = mais_perto()
	if alvo == null:
		onomatopeia("NINGUEM AQUI!", PAPEL)
		return false
	comecar(Etapa.IndoAtacar)
	return true

# atacando, chega pelas costas (o lado contrário de onde ele olha); conversando, pelo lado em que ela está
func lugar_perto_do_alvo() -> Vector2:
	var house = GameManager.house
	var atacando = etapa == Etapa.IndoAtacar
	var lado = (1.0 if alvo.sprite.flip_h else -1.0) if atacando else (1.0 if global_position.x >= alvo.global_position.x else -1.0)
	var distancia = distancia_facada if atacando else distancia_conversa
	var ponto = alvo.global_position + Vector2(lado * distancia, 0)
	if house.eh_parede(ponto):
		ponto = alvo.global_position - Vector2(lado * distancia, 0)
	return house.ponto_na_casa(ponto)

func ir_ate_alvo(delta: float) -> void:
	tempo_etapa += delta
	if not alvo_ok() or tempo_etapa > tempo_max_indo:
		desistir()
		return
	# ele espera parado (como faz com os inimigos)
	alvo.esperar_inimigo()
	var destino = lugar_perto_do_alvo()
	if global_position.distance_to(destino) <= 4.0:
		chegou()
		return
	andar_pelo_caminho(destino, velocidade * delta)

func chegou() -> void:
	virar_para(global_position.direction_to(alvo.global_position))
	ultima_posicao = global_position
	if etapa == Etapa.IndoAtacar:
		comecar(Etapa.Atacando)
		facadas = 0
		alvo.atordoar(3.0)
		sprite.play("ataque")
	else:
		comecar(Etapa.Conversando)
		alvo.atordoar(tempo_conversa + 0.5)
		alvo.sair_do_ponto()
		# ele vira pra ela (o desenho dos convidados olha pra direita)
		alvo.sprite.flip_h = alvo.global_position.x > global_position.x
		onomatopeia("PSST...", PAPEL)

func _on_quadro_mudou() -> void:
	if sprite.animation == &"ataque" and sprite.frame in quadros_facada:
		esfaquear()

func _on_animacao_acabou() -> void:
	if sprite.animation == &"ataque":
		sprite.play("andar")
		sprite.stop()
		terminar_acao()

# cada facada leva um pedaço do medo (cada uma com nome próprio, senão a repetição comia as outras);
# na primeira, quem está no mesmo cômodo vê e se assusta também
func esfaquear() -> void:
	facadas += 1
	if not alvo_ok():
		return
	var house = GameManager.house
	if facadas == 1:
		var comodo = house.comodo_em(alvo.global_position)
		for npc in get_tree().get_nodes_in_group("npc"):
			if npc != alvo and npc.global_position.distance_to(alvo.global_position) <= raio_testemunha and house.comodo_em(npc.global_position) == comodo:
				npc.tomar_susto("testemunha", medo_testemunha, self)
	alvo.tomar_susto("facada%d" % facadas, roundi(medo_ataque / float(quadros_facada.size())), self)
	Onomatopeia.soltar(["TCHAK!", "SHLAK!", "TCHAK!"][(facadas - 1) % 3], alvo.global_position + Vector2(randf_range(-30.0, 30.0), -150.0), COR, 3.0 + facadas * 0.5)
	var som = GameManager.som.tocar("cavaleiro")
	if som:
		som.pitch_scale = 1.3 + facadas * 0.1
	GameManager.hitstop(0.05)
	house.camera.tremer(3.0 + 2.0 * facadas)
	house.pos.chutar(2.0 + facadas)

# ---------- Manipular
func manipular() -> bool:
	# no corpo provisório não troca de novo
	if ocupado() or hospedeiro:
		return false
	alvo = mais_perto(true)
	if alvo == null:
		onomatopeia("NINGUEM AQUI!", PAPEL)
		return false
	comecar(Etapa.IndoConversar)
	return true

func conversar(delta: float) -> void:
	tempo_etapa += delta
	if not alvo_ok():
		desistir()
	elif tempo_etapa >= tempo_conversa:
		trocar_de_corpo()

# o corpo dela cai no chão e ela entra no convidado: ele passa a ter o desenho dela (some até ela voltar)
func trocar_de_corpo() -> void:
	var house = GameManager.house
	hospedeiro = alvo
	terminar_acao()
	corpo = Sprite2D.new()
	corpo.texture = sprite.sprite_frames.get_frame_texture(&"andar", 0)
	corpo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	corpo.offset = sprite.offset
	corpo.flip_h = sprite.flip_h
	corpo.scale = escala_desenho
	# deitado é coisa do chão: fica embaixo de quem está em pé e das paredes
	house.efeitos_chao.add_child(corpo)
	corpo.global_position = global_position
	# cai duro (o pivô é nos pés) pra trás, longe de quem ela conversou, ou pro lado que tem chão
	var lado = lado_da_queda()
	var cai = corpo.create_tween()
	cai.tween_property(corpo, "rotation", lado * PI / 2.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	cai.tween_property(corpo, "rotation", lado * PI * 0.42, 0.07)
	cai.tween_property(corpo, "rotation", lado * PI / 2.0, 0.1)
	soltar_fumaca(global_position)

	global_position = hospedeiro.global_position
	ultima_posicao = global_position
	# olhando pro mesmo lado que ele olhava (o desenho dele é virado pra direita)
	sprite.flip_h = not hospedeiro.sprite.flip_h
	soltar_fumaca(global_position)
	hospedeiro.hide()
	hospedeiro.set_process(false)
	hospedeiro.set_physics_process(false)
	hospedeiro.remove_from_group("npc")
	# a casa ainda conta ele (senão a partida acabava com ele escondido)
	hospedeiro.add_to_group("possuido")
	tempo_possessao = duracao_possessao
	assustados_corpo.clear()

	piscar(2, 0.06)
	onomatopeia("POSSUIDO!", COR)
	var som = GameManager.som.tocar("vush")
	if som:
		som.pitch_scale = 0.7
	GameManager.hitstop(0.08)
	house.camera.tremer(5.0)
	house.pos.chutar(4.0)

# o lado (1 direita, -1 esquerda) com mais chão livre pro corpo deitado; empate, pra trás
func lado_da_queda() -> float:
	var melhor = -frente()
	var livre_melhor = -1.0
	for lado in [-frente(), frente()]:
		var livre = 0.0
		while livre < 110.0 and not GameManager.house.eh_parede(global_position + Vector2(lado * (livre + 10.0), 0)):
			livre += 10.0
		if livre > livre_melhor:
			melhor = lado
			livre_melhor = livre
	return melhor

func possessao(delta: float) -> void:
	tempo_possessao -= delta
	if is_instance_valid(hospedeiro):
		hospedeiro.global_position = global_position
	if is_instance_valid(corpo):
		for npc in get_tree().get_nodes_in_group("npc"):
			if not assustados_corpo.has(npc) and npc.global_position.distance_to(corpo.global_position) <= raio_corpo:
				assustados_corpo[npc] = true
				npc.tomar_susto("corpo", medo_corpo, self)
				Onomatopeia.soltar("UM CORPO!", npc.global_position + Vector2(0, -200), PAPEL, 3.0)
	# no meio de uma ação, espera ela acabar
	if tempo_possessao <= 0.0 and etapa == Etapa.Livre:
		devolver_corpo(true)
		aparecer()

# o convidado volta onde ela está (com um nível a mais de medo) e ela volta pro corpo caído.
# com_medo false: ela saiu da casa (capturada, troca de cena) e só devolve o corpo
func devolver_corpo(com_medo: bool) -> void:
	var npc = hospedeiro
	hospedeiro = null
	if is_instance_valid(npc):
		npc.sprite.flip_h = not sprite.flip_h
		npc.show()
		npc.set_process(true)
		npc.set_physics_process(true)
		npc.remove_from_group("possuido")
		npc.add_to_group("npc")
		if com_medo:
			if npc.nivel_medo < 5:
				npc.subir_nivel()
			if GameManager.house.amanheceu:
				npc.fugir()
	if is_instance_valid(corpo):
		global_position = corpo.global_position
		sprite.flip_h = corpo.flip_h
		corpo.queue_free()
	corpo = null
	ultima_posicao = global_position

func _exit_tree() -> void:
	if hospedeiro:
		devolver_corpo(false)

func soltar_fumaca(onde: Vector2) -> void:
	var fumaca = FUMACA.instantiate()
	fumaca.position = get_parent().to_local(onde)
	get_parent().add_child(fumaca)

# ---------- Cantar
func cantar() -> bool:
	if ocupado():
		return false
	var house = GameManager.house
	var comodos = house.regionsHouse.duplicate()
	comodos.shuffle()
	destinos.clear()
	for comodo in comodos.slice(0, comodos_cantar):
		destinos.append(house.ponto_na_casa(centro_do_comodo(comodo)))
	cantados.clear()
	comecar(Etapa.Cantando)
	proxima_fala = 0.0
	return true

func centro_do_comodo(comodo: NavigationRegion2D) -> Vector2:
	var contorno = comodo.navigation_polygon.get_outline(0)
	var soma = Vector2.ZERO
	for p in contorno:
		soma += p
	return comodo.to_global(soma / contorno.size())

func correr_cantando(delta: float) -> void:
	tempo_etapa += delta
	assustar_cantando()
	if destinos.is_empty() or tempo_etapa > tempo_max_cantar:
		parar_de_cantar()
		return
	var antes = global_position
	andar_pelo_caminho(destinos[0], velocidade_cantar * delta)
	# chegou, ou não tem caminho até lá: próximo cômodo
	if global_position.distance_to(destinos[0]) <= 8.0 or global_position == antes:
		destinos.pop_front()

# todo mundo do cômodo em que ela está (no corredor, quem estiver perto), uma vez cada
func assustar_cantando() -> void:
	var house = GameManager.house
	var comodo = house.comodo_em(global_position)
	var novos = get_tree().get_nodes_in_group("npc").filter(func(npc):
		return not cantados.has(npc) and ((comodo != "" and house.comodo_em(npc.global_position) == comodo) or global_position.distance_to(npc.global_position) <= raio_cantar))
	if novos.is_empty():
		return
	for npc in novos:
		cantados[npc] = true
	var medo = medo_em_grupo(medo_cantar, novos.size())
	sentir_grupo(novos)
	for npc in novos:
		npc.tomar_susto("cantar", medo, self)

# cansou: fica parada a recarga inteira do Cantar, sem usar nada
func parar_de_cantar() -> void:
	terminar_acao()
	destinos.clear()
	for acao in acoes:
		if acao.metodo == &"cantar":
			descanso = acao.recarga
			recarga_restante[acao] = acao.recarga
	proxima_fala = 0.0

# as outras ações ficam recarregando junto com o descanso (o menu mostra que não dá)
func descansar(delta: float) -> void:
	descanso = maxf(descanso - delta, 0.0)
	for acao in acoes:
		recarga_restante[acao] = maxf(recarga_restante.get(acao, 0.0), minf(descanso, acao.recarga))
