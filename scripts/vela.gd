extends Node2D

# vela do hub: um dos 4 desenhos de vela dos props, com a luz tremendo (luz.gd), o brilho da chama e
# faíscas e fumacinha subindo. aticar() faz a chama labaredar um instante (o Jogar do hub chama) e
# surgir() faz ela brotar do chão (a intro do hub)

const TEXTURAS = [
	preload("res://assets/PROPS/vela1-8705.png"),
	preload("res://assets/PROPS/vela2-8706.png"),
	preload("res://assets/PROPS/vela3-8709.png"),
	preload("res://assets/PROPS/vela4-870b.png"),
]
# altura da chama de cada desenho, já na escala da vela
const CHAMA = [-36.0, -44.0, -52.0, -44.0]
const FUMACA = preload("res://scene/fumaca.tscn")

@export_range(0, 3) var modelo: int = 0

var energia: float
var labareda: float = 0.0
var tempo: float = randf() * 10.0

@onready var luz: PointLight2D = $luz
@onready var halo: Sprite2D = $halo

func _ready() -> void:
	$sprite.texture = TEXTURAS[modelo]
	for no in [$luz, $halo, $faiscas, $fumaca]:
		no.position.y = CHAMA[modelo]
	energia = luz.energia_base

func _process(delta: float) -> void:
	tempo += delta
	labareda = move_toward(labareda, 0.0, delta * 1.5)
	luz.energia_base = energia * (1.0 + labareda * 3.0)
	# o brilho da chama treme junto com a luz
	var tremor = 1.0 + 0.12 * sin(tempo * 17.0) * sin(tempo * 7.3)
	halo.scale = Vector2.ONE * 0.14 * tremor * (1.0 + labareda * 1.5)

func aticar(forca: float = 1.0) -> void:
	labareda = maxf(labareda, forca)

# brota do chão numa fumacinha, esticando com um quique, e a chama acende labaredando
func surgir() -> void:
	show()
	var fumaca = FUMACA.instantiate()
	fumaca.scale = Vector2.ONE * 0.5
	# do lado da pasta das velas, que só tem vela
	get_parent().add_sibling(fumaca)
	fumaca.global_position = global_position
	scale = Vector2(1.4, 0.0)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	aticar(1.5)
