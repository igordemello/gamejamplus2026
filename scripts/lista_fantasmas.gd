extends "res://scripts/quadro.gd"

# os fantasmas que estão na casa, uma linha por fantasma (scene/ui/linha_fantasma.tscn), embaixo dos moradores.
# abre e fecha como o dos moradores, mas só existe com algum fantasma na casa: surge aberta no primeiro

const LINHA = preload("res://scene/ui/linha_fantasma.tscn")

@onready var grade: GridContainer = %grade
@onready var contagem: Label = %contagem

var quantos: int = 0
var tween_contagem: Tween

func _ready() -> void:
	super()
	hide()

func _process(delta: float) -> void:
	var linhas = grade.get_children()
	var chegando = 0
	var fantasmas = get_tree().get_nodes_in_group("fantasma")
	for fantasma in fantasmas:
		if not linhas.any(func(l): return l.fantasma == fantasma):
			var linha = LINHA.instantiate()
			grade.add_child(linha)
			linha.mostrar(fantasma, ui.get_node("painel_fantasmas/lista").get_children(), 0.05 * chegando)
			chegando += 1
	if fantasmas.size() != quantos:
		if quantos > 0:
			tween_contagem = ui.pular(contagem, tween_contagem, 1.5 if fantasmas.size() > quantos else 0.7)
		quantos = fantasmas.size()
		contagem.text = "(%d)" % quantos
	# some quando a última linha termina de sumir
	var tem = grade.get_child_count() > 0
	if tem and not visible:
		aparecer()
	elif not tem and visible:
		hide()
	if visible:
		super(delta)

# o primeiro fantasma: a janela surge aberta
func aparecer() -> void:
	show()
	posicionado = false
	aberto = true
	if tween_abertura:
		tween_abertura.kill()
	mostrar(1.0)
	modulate.a = 0.0
	var tween = create_tween().set_ignore_time_scale()
	tween.tween_property(self, "modulate:a", 1.0, 0.25)
