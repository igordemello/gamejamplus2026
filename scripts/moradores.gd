extends "res://scripts/quadro.gd"

# os convidados da fase, uma linha por npc (scene/ui/morador.tscn) com o retrato e o emoji do nível de medo.
# fica embaixo dos objetivos (no endless, do placar). clique numa linha abre a ficha do npc (lore), com zoom nele.

const LINHA = preload("res://scene/ui/morador.tscn")

# um por nível de medo (1 normal ... 5 fugindo)
@export var emojis: Array[Texture2D] = []
# no endless quem saiu some da lista depois desse tempo, senão as ondas enchem a tela
@export var tempo_sumir: float = 4.0

@onready var grade: GridContainer = %grade
@onready var contagem: Label = %contagem

var na_festa: int = -1
var tween_contagem: Tween

func _process(delta: float) -> void:
	var linhas = grade.get_children()
	# quem chegou entra no fim da lista: os convidados no começo, depois os inimigos e as ondas do endless
	var chegando = 0
	for npc in get_tree().get_nodes_in_group("npc"):
		if not linhas.any(func(l): return l.npc == npc):
			var linha = LINHA.instantiate()
			grade.add_child(linha)
			linha.mostrar(npc, emojis, 0.05 * chegando)
			chegando += 1
	if GameManager.endless:
		for linha in linhas:
			if linha.fora > tempo_sumir and linha.is_processing():
				linha.sumir()
	var agora = grade.get_children().filter(func(l): return l.estado == "" or l.estado == "Possuído").size()
	if agora != na_festa:
		if na_festa >= 0:
			tween_contagem = ui.pular(contagem, tween_contagem, 1.5 if agora > na_festa else 0.7)
		na_festa = agora
		contagem.text = "(%d)" % agora
	super(delta)

func painel_acima() -> Control:
	if not acima.visible and GameManager.house.endless:
		return GameManager.house.endless.get_node("placar/painel")
	return acima
