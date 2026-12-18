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
# ordem das propriedades da campanha
const FASES_CAMPANHA = ["res://scene/fases/casa/casa.tscn", "res://scene/fases/hospital/hospital.tscn"]
const ORDEM_RANKS = ["C", "B", "A", "S"]
signal slot_alterado
# o slot ativo guarda as vitórias, ranks e recordes por propriedade
const ARQUIVO_SAVES = "user://saves.cfg"
const QUANTIDADE_SLOTS = 3
const TAMANHO_NOME_SLOT = 24
var slots: Dictionary = {}
var slot_ativo: int = 1
var saves_bloqueados: bool = false
var fases_vencidas: Array = []
var ranks_campanha: Dictionary = {}
var recordes_endless: Dictionary = {}
# melhor recorde geral, inclusive o dos saves antigos sem identificação de mapa
var recorde_endless: int = 0
# o guia da Infinitude já foi visto neste slot (só abre sozinho na primeira partida)
var guia_endless_visto: bool = false
# pra testar: ligue pelo Remote e toda fase do menu fica liberada
var liberar_fases: bool = false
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
	carregar_saves()

func novo_slot(numero: int) -> Dictionary:
	return {"nome": "Slot %d" % numero, "fases_vencidas": [], "ranks": {}, "recordes": {}, "recorde": 0}

func carregar_saves() -> void:
	saves_bloqueados = false
	var arquivo = ConfigFile.new()
	if FileAccess.file_exists(ARQUIVO_SAVES):
		if arquivo.load(ARQUIVO_SAVES) == OK:
			var dados = arquivo.get_value("saves", "slots", {})
			var ativo = arquivo.get_value("saves", "ativo", 1)
			if saves_validos(dados, ativo):
				# slots de versões anteriores não tinham rank nem recorde por mapa
				for slot in dados.values():
					if not slot.has("ranks"):
						slot.ranks = {}
					if not slot.has("recordes"):
						slot.recordes = {}
				slots = dados
				slot_ativo = ativo
				aplicar_slot()
				return
		# não sobrescreve um arquivo existente que não conseguiu ler
		saves_bloqueados = true
		push_error("Não foi possível carregar os saves.")
		slots = {1: novo_slot(1)}
		slot_ativo = 1
		aplicar_slot()
		return

	# primeira vez: importa os arquivos das versões sem slots
	var progresso = ConfigFile.new()
	var endless_antigo = ConfigFile.new()
	progresso.load("user://progresso.cfg")
	endless_antigo.load("user://endless.cfg")
	var primeiro = novo_slot(1)
	primeiro.fases_vencidas = progresso.get_value("progresso", "fases_vencidas", [])
	primeiro.recorde = endless_antigo.get_value("endless", "recorde", 0)
	slots = {1: primeiro}
	slot_ativo = 1
	aplicar_slot()
	salvar_slots(slots, 1)

func saves_validos(dados, ativo) -> bool:
	if not dados is Dictionary or not ativo is int or not dados.has(ativo):
		return false
	for numero in dados:
		if not numero is int or numero < 1 or numero > QUANTIDADE_SLOTS:
			return false
		var slot = dados[numero]
		if not slot is Dictionary or not slot.get("nome") is String or not slot.get("fases_vencidas") is Array or not slot.get("recorde") is int:
			return false
		if not slot.get("ranks", {}) is Dictionary or not slot.get("recordes", {}) is Dictionary:
			return false
	return true

func salvar_slots(novos: Dictionary, ativo: int) -> bool:
	if saves_bloqueados:
		return false
	var arquivo = ConfigFile.new()
	arquivo.set_value("saves", "slots", novos)
	arquivo.set_value("saves", "ativo", ativo)
	# grava em outro arquivo antes de substituir o save anterior
	var temporario = ARQUIVO_SAVES + ".tmp"
	var erro = arquivo.save(temporario)
	if erro == OK:
		erro = DirAccess.rename_absolute(temporario, ARQUIVO_SAVES)
	if erro != OK:
		push_error("Não foi possível gravar os saves: %s" % error_string(erro))
		return false
	slots = novos
	slot_ativo = ativo
	return true

func aplicar_slot() -> void:
	var dados: Dictionary = slots[slot_ativo]
	fases_vencidas = dados.fases_vencidas.duplicate()
	ranks_campanha = dados.ranks.duplicate()
	recordes_endless = dados.recordes.duplicate()
	recorde_endless = dados.recorde
	guia_endless_visto = dados.get("guia_endless", false)
	time_endless = []
	endless = false
	slot_alterado.emit()

func criar_slot(numero: int) -> bool:
	if numero < 1 or numero > QUANTIDADE_SLOTS or slots.has(numero):
		return false
	var novos = slots.duplicate(true)
	novos[numero] = novo_slot(numero)
	if not salvar_slots(novos, numero):
		return false
	aplicar_slot()
	return true

func carregar_slot(numero: int) -> bool:
	if not slots.has(numero):
		return false
	if numero == slot_ativo:
		return true
	if not salvar_slots(slots, numero):
		return false
	aplicar_slot()
	return true

func renomear_slot(numero: int, nome: String) -> bool:
	nome = nome.strip_edges()
	if not slots.has(numero) or nome.is_empty() or nome.length() > TAMANHO_NOME_SLOT:
		return false
	var novos = slots.duplicate(true)
	novos[numero].nome = nome
	return salvar_slots(novos, slot_ativo)

func excluir_slot(numero: int) -> bool:
	if not slots.has(numero):
		return false
	var novos = slots.duplicate(true)
	novos.erase(numero)
	var ativo = slot_ativo
	var apagou_ativo = numero == ativo
	if apagou_ativo:
		if novos.is_empty():
			# sempre há um slot ativo para o autosave
			novos[numero] = novo_slot(numero)
		else:
			ativo = novos.keys().min()
	if not salvar_slots(novos, ativo):
		return false
	if apagou_ativo:
		aplicar_slot()
	return true

func proxima_fase_pendente() -> String:
	for cena in FASES_CAMPANHA:
		if not fases_vencidas.has(cena):
			return cena
	return ""

func campanha_concluida() -> bool:
	return proxima_fase_pendente().is_empty()

func primeira_fase_concluida() -> bool:
	return fases_vencidas.has(FASES_CAMPANHA[0])

# a tela de vitória chama no fim de uma fase da campanha; refazer conserva o melhor rank
func vencer_fase(cena: String, rank: String) -> void:
	var vencida = fases_vencidas.has(cena)
	var anterior = ranks_campanha.get(cena, "")
	if vencida and ORDEM_RANKS.find(rank) <= ORDEM_RANKS.find(anterior):
		return
	var novos = slots.duplicate(true)
	if not vencida:
		novos[slot_ativo].fases_vencidas.append(cena)
	novos[slot_ativo].ranks[cena] = rank
	if salvar_slots(novos, slot_ativo):
		fases_vencidas = novos[slot_ativo].fases_vencidas.duplicate()
		ranks_campanha = novos[slot_ativo].ranks.duplicate()

# fechou o guia da Infinitude: não abre mais sozinho neste slot
func marcar_guia_endless() -> void:
	if guia_endless_visto:
		return
	guia_endless_visto = true
	var novos = slots.duplicate(true)
	novos[slot_ativo].guia_endless = true
	salvar_slots(novos, slot_ativo)

func recorde_da_fase(cena: String) -> int:
	return recordes_endless.get(cena, 0)

func salvar_recorde_endless(cena: String, pontos: int) -> void:
	if pontos <= recorde_da_fase(cena):
		return
	var novos = slots.duplicate(true)
	novos[slot_ativo].recordes[cena] = pontos
	novos[slot_ativo].recorde = maxi(recorde_endless, pontos)
	if salvar_slots(novos, slot_ativo):
		recordes_endless = novos[slot_ativo].recordes.duplicate()
		recorde_endless = novos[slot_ativo].recorde

# a casa chama quando começa (também no Jogar de novo)
func comecar_partida() -> void:
	sustos = SUSTOS_INICIAIS
	moedas_morte = 0
	total_sustos = 0
	mortes = 0

# número pra mostrar na tela: até 999 como é; depois 1.23K, 45.6M, 789B... (o endless infla tudo).
# corta em vez de arredondar, senão 999.999 virava "1000K"
const SUFIXOS = ["K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No"]
func numero(n: float) -> String:
	if absf(n) < 1000.0:
		return str(int(n))
	var k = -1
	while absf(n) >= 1000.0 and k < SUFIXOS.size() - 1:
		n /= 1000.0
		k += 1
	if absf(n) < 10.0:
		return "%.2f%s" % [floorf(n * 100.0) / 100.0, SUFIXOS[k]]
	if absf(n) < 100.0:
		return "%.1f%s" % [floorf(n * 10.0) / 10.0, SUFIXOS[k]]
	return "%d%s" % [int(n), SUFIXOS[k]]

# multiplicador pra mostrar: x1.50, x12.3, x456, x7.89K
func multiplicador(m: float) -> String:
	if m < 10.0:
		return "x%.2f" % (floorf(m * 100.0) / 100.0)
	if m < 100.0:
		return "x%.1f" % (floorf(m * 10.0) / 10.0)
	return "x" + numero(m)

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
