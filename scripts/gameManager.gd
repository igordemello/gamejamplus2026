extends Node

var wander_radius: float = 200.0

const SUSTOS_INICIAIS = 5
# as duas moedas: a de susto (+1 a cada nível de medo) compra fantasmas; a de morte (+1 a cada infarto)
# compra os de tier 3 e libera habilidades
var sustos: int = SUSTOS_INICIAIS
var moedas_morte: int = 0
# estatísticas da partida: quantas vezes alguém subiu de nível e quantos infartaram (os inimigos chegam por elas)
var total_sustos: int = 0
var mortes: int = 0
# pra testar: ligue pelo Remote (root/GameManager) e os inimigos (policial, padre e cientista) somem e não chegam mais
var sem_inimigos: bool = false
# modo escolhido na seleção de fases, e o time do último endless (nomes das cartas), que volta marcado no Jogar de novo
var endless: bool = false
var time_endless: Array = []
# fases da campanha vencidas (esvaziou e cumpriu pelo menos um objetivo): cada uma destranca a próxima do menu
const ARQUIVO_PROGRESSO = "user://progresso.cfg"
var fases_vencidas: Array = []
# pra testar: ligue pelo Remote e toda fase do menu fica liberada
var liberar_fases: bool = false
# o hub abre direto na seleção de fases (a tela de vitória liga antes de voltar pro hub)
var abrir_selecao_fases: bool = false
# o hub começa colado no pentagrama com o Jogar só quando o jogo abre; voltando de uma fase, já abre afastado
var intro_hub: bool = true

var house: House
# música e efeitos sonoros
var som: Node = preload("res://scripts/som.gd").new()
# um tween só mexe no time_scale da câmera lenta (menu de ações e arraste de carta): quem pede por último vale
var tween_tempo: Tween

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	add_child(som)
	# Sprite2D no grupo global "levitavel" vira objeto levitável sozinho, como o "quebravel" do diabrete
	get_tree().node_added.connect(func(node: Node):
		if node is Sprite2D and node.get_script() == null and node.is_in_group("levitavel"):
			node.set_script(load("res://scripts/objeto_levitavel.gd")))
	Config.carregar()
	var progresso = ConfigFile.new()
	if progresso.load(ARQUIVO_PROGRESSO) == OK:
		fases_vencidas = progresso.get_value("progresso", "fases_vencidas", [])

# a casa chama quando a partida da campanha acaba com vitória
func vencer_fase(cena: String) -> void:
	if fases_vencidas.has(cena):
		return
	fases_vencidas.append(cena)
	var progresso = ConfigFile.new()
	progresso.set_value("progresso", "fases_vencidas", fases_vencidas)
	progresso.save(ARQUIVO_PROGRESSO)

# a casa chama quando começa (também no Jogar de novo)
func comecar_partida() -> void:
	sustos = SUSTOS_INICIAIS
	moedas_morte = 0
	total_sustos = 0
	mortes = 0

# a câmera lenta entra e sai deslizando (em tempo real, e termina mesmo se pausar no meio)
func mudar_tempo(alvo: float, duracao: float) -> void:
	if tween_tempo:
		tween_tempo.kill()
	tween_tempo = create_tween().set_ignore_time_scale().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween_tempo.tween_property(Engine, "time_scale", alvo, duracao)

# volta ao normal na hora (saiu da casa, pausou pro menu ou acabou a partida no meio da câmera lenta)
func tempo_normal() -> void:
	if tween_tempo:
		tween_tempo.kill()
	Engine.time_scale = 1.0

# congela o jogo um instante pra dar peso num susto grande;
# não mexe se o menu de ações já estiver em câmera lenta
func hitstop(duracao: float) -> void:
	if Engine.time_scale != 1.0:
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(duracao, true, false, true).timeout
	if Engine.time_scale == 0.05:
		Engine.time_scale = 1.0
