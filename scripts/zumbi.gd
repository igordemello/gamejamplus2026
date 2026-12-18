extends Fantasma

# o bafo sai em volta dele: todo mundo nesse círculo se assusta e fica paralisado
@export var raio_bafo: float = 220.0
@export var medo_bafo: int = 24
@export var paralisia_bafo: float = 2.0
@export var nuvens_bafo: int = 8

# dentro da casa ele vai bem devagar; lá fora, só se reposicionando, anda mais rápido
@export var velocidade: float = 75.0
@export var velocidade_fora: float = 150.0
# distância andando (contornando a casa e entrando pela porta), não em linha reta
@export var alcance_arranhao: float = 2500.0
@export var tempo_max_perseguindo: float = 30.0
@export var distancia_arranhao: float = 30.0
@export var medo_arranhao: int = 54
# quadro da animação em que a garra chega na pessoa
@export var quadro_arranhao: int = 3

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
# camadas 1 (casa) e 2 (navegacao_fora + link da porta): os NPCs só usam a 1
@onready var agente: NavigationAgent2D = $NavigationAgent2D

var alvo: Npc
var perseguindo: bool = false
# a garra já desceu nessa perseguição: daí em diante a recarga conta
var golpeou: bool = false
var tempo_perseguindo: float = 0.0
var rever_alvo: float = 0.0
var tempo_andando: float = 0.0
var voltando: bool = false
# onde estava quando saiu pra arranhar; volta pra cá depois
var casa: Vector2
# lá fora, de vez em quando a câmera afasta de leve pra lembrar que ele existe
@export var intervalo_lembrete: float = 30.0
var proximo_lembrete: float = 0.0
# pra onde ele olha: cada direção tem a sua folha (frente, costas, esquerda, direita)
var direcao: String = "frente"
var ultima_posicao: Vector2
var parado: float = 0.0

func _ready() -> void:
	# O quadro inicial é de repouso. Uma animação de ataque parada deixava ocupado() sempre verdadeiro.
	sprite.animation = "andar_" + direcao
	sprite.stop()
	sprite.frame_changed.connect(_on_quadro_mudou)
	sprite.animation_finished.connect(_on_animacao_acabou)

func _process(delta: float) -> void:
	super(delta)
	# andando ele cambaleia de um lado pro outro
	tempo_andando += delta
	var andando = andando_atras() or voltando
	sprite.rotation = sin(tempo_andando * 5.0) * 0.12 if andando else 0.0
	sprite.speed_scale = 2.0 if andando else 1.0
	animar(delta)
	# a recarga do arranhão começa no golpe, não no clique: até lá ela nem aparece
	if perseguindo and not golpeou:
		liberar_recarga(&"arranhao")
	lembrar_jogador(delta)

func _physics_process(delta: float) -> void:
	if andando_atras():
		perseguir(delta)
	elif voltando and not arranhando():
		andar_ate(casa, velocidade_fora * delta)
		if global_position.distance_to(casa) <= 2.0:
			global_position = casa
			voltando = false

func perseguir(delta: float) -> void:
	tempo_perseguindo += delta
	if tempo_perseguindo > tempo_max_perseguindo:
		perseguindo = false
		voltando = true
		return
	# A primeira pessoa que entrar no alcance tem prioridade sobre o destino da perseguição.
	if atacar_quem_alcancou():
		return
	rever_alvo -= delta
	if rever_alvo <= 0.0 or not is_instance_valid(alvo) or not alvo.is_in_group("npc"):
		alvo = npc_mais_perto()
		rever_alvo = 0.3
	if alvo == null:
		perseguindo = false
		voltando = true
		return
	var lento = not GameManager.house.fora_de_casa(global_position)
	andar_ate(alvo.global_position, (velocidade if lento else velocidade_fora) * delta)
	atacar_quem_alcancou()

func atacar_quem_alcancou() -> bool:
	for npc in npcs_perto(distancia_arranhao):
		# Estar perto em linha reta não basta se houver uma parede entre os dois.
		if distancia_andando(npc.global_position) > distancia_arranhao:
			continue
		alvo = npc
		virar_para(alvo.global_position - global_position)
		var anim = "arranhao_" + direcao
		alvo.atordoar(sprite.sprite_frames.get_frame_count(anim) / sprite.sprite_frames.get_animation_speed(anim))
		sprite.play(anim)
		return true
	return false

# segue o caminho da navegação: lá fora contorna a casa e entra pela porta da frente
func andar_ate(destino: Vector2, passo: float) -> void:
	if agente.target_position.distance_to(destino) > 8.0:
		agente.target_position = destino
	var proximo = agente.get_next_path_position()
	if agente.is_navigation_finished() and (not perseguindo or global_position.distance_to(destino) <= 8.0):
		proximo = destino
	if proximo.distance_to(global_position) > 1.0:
		virar_para(proximo - global_position)
	global_position = global_position.move_toward(proximo, passo)

# quanto ele anda até lá pelo caminho (INF se não tiver caminho)
func distancia_andando(ate: Vector2) -> float:
	var caminho = NavigationServer2D.map_get_path(agente.get_navigation_map(), global_position, ate, true, agente.navigation_layers)
	if caminho.is_empty() or caminho[-1].distance_to(ate) > distancia_arranhao:
		return INF
	var total = global_position.distance_to(caminho[0]) + caminho[-1].distance_to(ate)
	for i in range(1, caminho.size()):
		total += caminho[i - 1].distance_to(caminho[i])
	return total

# em tempo real não importa: só conta enquanto o jogo roda normal (menu, carta e mira deixam lento)
func lembrar_jogador(delta: float) -> void:
	proximo_lembrete -= delta
	if proximo_lembrete > 0.0 or Engine.time_scale < 1.0 or not GameManager.house.fora_de_casa(global_position):
		return
	proximo_lembrete = intervalo_lembrete if GameManager.house.camera.lembrar_de(global_position) else 1.0

func area_de(acao: Acao) -> Dictionary:
	# o bafo passa pela parede: o círculo inteiro
	return {"centro": global_position, "raio": raio_bafo, "atravessa": true} if acao.metodo == &"bafo_do_medo" else {}

func ocupado_agora() -> bool:
	return ocupado() or voltando

func sortear_passeio() -> Vector2:
	for i in 8:
		var ponto = global_position + Vector2.from_angle(randf() * TAU) * randf_range(raio_passeio * 0.3, raio_passeio)
		if cabe_em(ponto):
			return ponto
	return Vector2.INF

func mover_passeio(destino: Vector2, passo: float) -> void:
	andar_ate(destino, passo)

func virar_para(para: Vector2) -> void:
	if absf(para.x) > absf(para.y):
		direcao = "direita" if para.x > 0.0 else "esquerda"
	elif para.y != 0.0:
		direcao = "frente" if para.y > 0.0 else "costas"

# andando toca o andar da direção; parado fica no primeiro quadro. ele anda na física,
# então só para depois de 0,1 s sem sair do lugar (tela acima de 60 Hz tem quadro sem física)
func animar(delta: float) -> void:
	if arranhando():
		return
	parado = 0.0 if global_position.distance_to(ultima_posicao) > 0.1 else parado + delta
	ultima_posicao = global_position
	if parado < 0.1:
		sprite.play("andar_" + direcao)
	else:
		sprite.animation = "andar_" + direcao
		sprite.stop()

func arranhando() -> bool:
	return perseguindo and sprite.animation.begins_with("arranhao")

func andando_atras() -> bool:
	return perseguindo and not arranhando()

func ocupado() -> bool:
	return arranhando() or perseguindo

func npcs_perto(raio: float) -> Array:
	var perto = get_tree().get_nodes_in_group("npc").filter(
		func(npc): return global_position.distance_to(npc.global_position) <= raio
	)
	perto.sort_custom(func(a, b): return global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position))
	return perto

# bafo em volta dele: todo mundo no círculo se assusta e fica paralisado (parede não segura)
func bafo_do_medo() -> bool:
	if ocupado():
		return false
	var perto = npcs_perto(raio_bafo)
	if perto.is_empty():
		return false
	virar_para(perto[0].global_position - global_position)
	onomatopeia("HUAAAA", Color(0.6, 1, 0.45))
	GameManager.som.tocar("zumbi_bafo")
	var medo = medo_em_grupo(medo_bafo, perto.size())
	sentir_grupo(perto)
	for npc in perto:
		npc.tomar_susto("bafo", medo, self)
		npc.atordoar(paralisia_bafo)
	soltar_nuvens()
	return true

# nuvens do bafo saindo em volta dele, as mais longe aparecendo depois e maiores
func soltar_nuvens() -> void:
	var y_sort = GameManager.house.y_sort
	var boca = global_position + Vector2(0, -40)
	var giro = randf() * TAU
	for i in nuvens_bafo:
		var distancia = raio_bafo * (0.3 + 0.6 * ((i * 3) % nuvens_bafo) / float(nuvens_bafo - 1))
		var direcao = Vector2.from_angle(giro + TAU * i / nuvens_bafo + randf_range(-0.2, 0.2))
		var nuvem = AnimatedSprite2D.new()
		nuvem.sprite_frames = sprite.sprite_frames
		nuvem.animation = &"bafo"
		nuvem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		nuvem.visible = false
		nuvem.position = y_sort.to_local(boca + direcao * distancia)
		nuvem.scale = Vector2.ONE * (1.0 + distancia / raio_bafo * 2.2)
		nuvem.rotation = randf() * TAU
		y_sort.add_child(nuvem)
		nuvem.animation_finished.connect(nuvem.queue_free)
		var tween = nuvem.create_tween()
		tween.tween_interval((distancia / raio_bafo - 0.3) * 0.4)
		tween.tween_callback(nuvem.show)
		tween.tween_callback(nuvem.play.bind("bafo"))

# vai arrastando os pés até a pessoa mais perto (pelo caminho, sem atravessar parede) e arranha
func arranhao() -> bool:
	if ocupado():
		return false
	var mais_perto = npc_mais_perto()
	if mais_perto == null:
		return false
	alvo = mais_perto
	perseguindo = true
	golpeou = false
	tempo_perseguindo = 0.0
	rever_alvo = 0.3
	# se já estava voltando, a casa continua sendo a de antes
	if not voltando:
		casa = global_position
	voltando = false
	return true

func npc_mais_perto() -> Npc:
	var mais_perto: Npc = null
	var menor = alcance_arranhao
	for npc in get_tree().get_nodes_in_group("npc"):
		var distancia = distancia_andando(npc.global_position)
		if distancia <= menor:
			menor = distancia
			mais_perto = npc
	return mais_perto

func _on_quadro_mudou() -> void:
	if arranhando() and not golpeou and sprite.frame == quadro_arranhao and is_instance_valid(alvo) and alvo.is_in_group("npc"):
		onomatopeia("SCRATCH!", Color(1, 0.35, 0.35))
		GameManager.som.tocar("zumbi_scratch")
		alvo.tomar_susto("arranhao", medo_arranhao, self)
		golpeou = true
		segurar_recarga(&"arranhao")
		GameManager.house.camera.tremer(4.0)

func _on_animacao_acabou() -> void:
	if arranhando():
		perseguindo = false
		voltando = true
		sprite.animation = "andar_" + direcao
