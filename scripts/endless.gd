extends Node

# modo endless (GameManager.endless): o jogador monta o time de fantasmas, chega uma onda de convidados
# a cada intervalo_onda e todo susto vale pontos. acaba quando a casa fica lotada por tempo demais.
# na campanha este nó se apaga sozinho

# pontos por motivo, vezes o número da onda
const PONTOS = {"susto": 10, "fuga": 100, "morte": 300}
const ARQUIVO_RECORDE = "user://endless.cfg"

@export var cena_npc: PackedScene
@export var intervalo_onda: float = 300.0
# a onda n traz convidados_base + n pessoas
@export var convidados_base: int = 3
# mais gente que isso na casa por tempo_lotado segundos e a festa vira um sucesso: fim do endless
@export var lotacao: int = 20
@export var tempo_lotado: float = 15.0

var house
var rodando: bool = false
var onda: int = 1
var falta_onda: float = 0.0
var pontos: int = 0
var contagem: Dictionary = {"susto": 0, "fuga": 0, "morte": 0}
# segundos seguidos acima da lotação
var lotado: float = 0.0
var tempo_jogo: float = 0.0
# os visuais dos convidados do começo: as ondas sorteiam entre eles
var visuais: Array = []
var tween_pontos: Tween

func _ready() -> void:
	if not GameManager.endless:
		queue_free()
		return
	$montar_time.pronto.connect(comecar_partida)

# a casa chama no _ready dela: placar no lugar dos objetivos e a tela de montar o time (scene/montar_time.tscn), com o jogo pausado
func comecar(casa) -> void:
	house = casa
	falta_onda = intervalo_onda
	visuais = get_tree().get_nodes_in_group("npc").map(func(n): return n.sprite.sprite_frames)
	casa.ui.painel_objetivos.hide()
	casa.ui.linha_relogio.hide()
	$placar.show()
	$montar_time.abrir(casa.ui.get_node("painel_fantasmas/lista").get_children(), GameManager.time_endless, recorde())
	atualizar_placar(visuais.size())
	get_tree().paused = true

# time escolhido: só as cartas dele ficam no baralho
func comecar_partida(time: Array) -> void:
	GameManager.time_endless = time
	var lista = house.ui.get_node("painel_fantasmas/lista")
	for carta in lista.get_children():
		if not carta.name in time:
			lista.remove_child(carta)
			carta.queue_free()
	lista.organizar()
	get_tree().paused = false
	rodando = true
	house.ui.letreiro("VALENDO!", get_viewport().get_visible_rect().size * Vector2(0.42, 0.3))

func _process(delta: float) -> void:
	if not rodando or get_tree().paused:
		return
	tempo_jogo += delta
	var na_casa = get_tree().get_nodes_in_group("npc").size()
	falta_onda -= delta
	# casa vazia antes da hora: bônus pelos segundos que sobraram e a próxima onda já vem
	if na_casa == 0 and falta_onda > 5.0:
		var bonus = int(falta_onda) * onda
		pontos += bonus
		house.ui.letreiro("CASA LIMPA! +%d" % bonus, get_viewport().get_visible_rect().size * Vector2(0.42, 0.3))
		GameManager.som.tocar_ui("objetivo")
		falta_onda = 5.0
	if falta_onda <= 0.0:
		chegar_onda()
	lotado = lotado + delta if na_casa > lotacao else 0.0
	if lotado >= tempo_lotado:
		fim()
		return
	atualizar_placar(na_casa)

# campainha, letreiro e os convidados novos entrando pela porta da frente, um atrás do outro
func chegar_onda() -> void:
	onda += 1
	falta_onda = intervalo_onda
	var porta = house.ponto_fuga.global_position
	house.ui.letreiro("ONDA %d!" % onda, get_viewport().get_visible_rect().size * Vector2(0.42, 0.3))
	Onomatopeia.soltar("DING DONG!", porta + Vector2(0, -110), Color(1, 0.95, 0.6))
	GameManager.som.tocar("objetivo")
	house.camera.lembrar_de(porta)
	for i in convidados_base + onda:
		var npc = cena_npc.instantiate()
		npc.house = house
		npc.visual = visuais.pick_random()
		house.y_sort.add_child(npc)
		npc.global_position = porta + Vector2(randf_range(-24.0, 24.0), 0.0)
		entrar(npc)
		await get_tree().create_timer(0.8, false).timeout

# quem chega não fica parado na porta: assim que a navegação sincroniza, vai pra festa
func entrar(npc) -> void:
	while is_instance_valid(npc) and not npc.navigation_ready:
		await get_tree().physics_frame
	if is_instance_valid(npc):
		npc.tempo_atividade = 0.0

# a casa repassa: susto que subiu nível, fuga e infarto
func pontuar(motivo: String) -> void:
	contagem[motivo] += 1
	pontos += PONTOS[motivo] * onda
	tween_pontos = house.ui.pular(%pontos, tween_pontos, 1.25)

func atualizar_placar(na_casa: int) -> void:
	%pontos.text = str(pontos)
	%onda.text = "Onda %d" % onda
	%convidados.text = "Lotação %d/%d" % [na_casa, lotacao]
	%convidados.modulate = Color(1, 0.3, 0.3) if na_casa > lotacao - 4 else Color.WHITE
	if lotado > 0.0:
		%proxima.text = "LOTADO! Esvazie em %d" % ceili(tempo_lotado - lotado)
		%proxima.modulate = Color(1, 0.3, 0.3, 0.75 + 0.25 * sin(Time.get_ticks_msec() / 120.0))
	else:
		var falta = ceili(falta_onda)
		%proxima.text = "Onda %d (+%d) em %d:%02d" % [onda + 1, convidados_base + onda + 1, falta / 60, falta % 60]
		%proxima.modulate = Color.WHITE

# lotou: guarda o recorde e mostra a tela do fim com os pontos
func fim() -> void:
	rodando = false
	house.acabou = true
	house.ui.letreiro("A FESTA LOTOU!", get_viewport().get_visible_rect().size * Vector2(0.42, 0.3))
	var antes = recorde()
	if pontos > antes:
		var arquivo = ConfigFile.new()
		arquivo.set_value("endless", "recorde", pontos)
		arquivo.save(ARQUIVO_RECORDE)
	await get_tree().create_timer(1.5, false).timeout
	house.get_node("vitoria").mostrar_endless(pontos, onda, contagem.fuga, GameManager.mortes, tempo_jogo, pontos > antes, maxi(antes, pontos))

func recorde() -> int:
	var arquivo = ConfigFile.new()
	arquivo.load(ARQUIVO_RECORDE)
	return arquivo.get_value("endless", "recorde", 0)
