extends Node2D

# fantasma de enfeite do hub: vai na raiz da instância da cena do fantasma, no lugar do script dele
# (o do jogo precisa da casa). fica parado onde está na cena, com a luz verde-água dos fantasmas.
# o hub esconde todos no começo e chama aparecer() quando o estouro do Jogar chega nele

const FUMACA = preload("res://scene/fumaca.tscn")

# voa (morcego, diabrete, palhaço): balança no ar
@export var voa: bool = false
# pode ser sorteado pro meio do pentagrama (cavaleiro e caveira não)
@export var pode_ir_pro_meio: bool = true
# fica no chão como gente (possuída, zumbi): a sombra nos pés e a respiração dos NPCs
@export var como_gente: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
var luz: PointLight2D
var tempo: float = randf() * 10.0
var y_base: float
var escala: Vector2
var escala_sprite: Vector2
var escondido: bool = false
# a luz acende forte quando ele aparece e vai voltando
var clarao: float = 0.0

func _ready() -> void:
	y_base = sprite.position.y
	escala = scale
	escala_sprite = sprite.scale
	luz = PointLight2D.new()
	luz.texture = preload("res://assets/luz.tres")
	luz.color = Color(0.55, 1.0, 0.8)
	luz.texture_scale = 0.9
	luz.position = sprite.position + sprite.offset * sprite.scale
	add_child(luz)
	if como_gente:
		# a sombra dos NPCs (raio 16 na escala 1.5 deles), crescendo com o desenho
		var sombra = Node2D.new()
		var raio = 16.0 * sprite.scale.x / 1.5
		sombra.position = sprite.position
		sombra.draw.connect(func():
			sombra.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
			sombra.draw_circle(Vector2.ZERO, raio, Color(0, 0, 0, 0.35)))
		add_child(sombra)
		move_child(sombra, 0)

func _process(delta: float) -> void:
	tempo += delta
	clarao = move_toward(clarao, 0.0, delta * 3.0)
	luz.energy = 0.55 + 0.15 * sin(tempo * 1.5) + clarao
	if voa:
		sprite.position.y = y_base + roundf(sin(tempo * 2.5) * 5.0)
	if como_gente:
		# a respiração dos NPCs: estica pra cima (o pivô é o pé) de 0 a 4 px, sempre em pixel inteiro
		var pixels = roundf((sin(tempo * 2.0) + 1.0) / 2.0 * 4.0)
		var altura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_height()
		sprite.scale.y = escala_sprite.y + pixels / altura

# o meio do que está desenhado, no mundo (o hub usa pra trocar o fantasma do meio do pentagrama).
# no headless a imagem não é lida: vale o meio do quadro
func meio() -> Vector2:
	var textura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var imagem = textura.get_image()
	var centro = Vector2(imagem.get_used_rect().get_center()) if imagem else textura.get_size() / 2.0
	if sprite.flip_h:
		centro.x = textura.get_width() - centro.x
	return sprite.to_global(sprite.offset - textura.get_size() / 2.0 + centro)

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
