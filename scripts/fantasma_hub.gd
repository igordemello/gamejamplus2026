extends Node2D

# fantasma de enfeite do hub: vai na raiz da instância da cena do fantasma, no lugar do script dele
# (o do jogo precisa da casa). fica parado onde está na cena, com a luz verde-água dos fantasmas.
# o hub esconde todos no começo e chama aparecer() quando o estouro do Jogar chega nele

const FUMACA = preload("res://scene/fumaca.tscn")

# voa (morcego, diabrete, palhaço): balança no ar
@export var voa: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
var luz: PointLight2D
var tempo: float = randf() * 10.0
var y_base: float
var escala: Vector2
var escondido: bool = false
# a luz acende forte quando ele aparece e vai voltando
var clarao: float = 0.0

func _ready() -> void:
	y_base = sprite.position.y
	escala = scale
	luz = PointLight2D.new()
	luz.texture = preload("res://assets/luz.tres")
	luz.color = Color(0.55, 1.0, 0.8)
	luz.texture_scale = 0.9
	luz.position = sprite.position + sprite.offset * sprite.scale
	add_child(luz)

func _process(delta: float) -> void:
	tempo += delta
	clarao = move_toward(clarao, 0.0, delta * 3.0)
	luz.energy = 0.55 + 0.15 * sin(tempo * 1.5) + clarao
	if voa:
		sprite.position.y = y_base + roundf(sin(tempo * 2.5) * 5.0)

func esconder() -> void:
	escondido = true
	hide()

# sai do nada numa fumaça, crescendo com um quique
func aparecer() -> void:
	escondido = false
	show()
	var fumaca = FUMACA.instantiate()
	fumaca.position = position + luz.position
	# do lado da pasta dos fantasmas, que só tem fantasma
	get_parent().add_sibling(fumaca)
	scale = escala * 0.2
	modulate.a = 0.0
	clarao = 2.5
	var tween = create_tween()
	tween.tween_property(self, "scale", escala, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 1.0, 0.15)
