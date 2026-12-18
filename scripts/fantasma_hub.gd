extends Node2D

# fantasma de enfeite do hub: vai na raiz da instância da cena do fantasma, no lugar do script dele
# (o do jogo precisa da casa). fica parado onde está na cena, com a luz verde-água dos fantasmas.
# o hub esconde todos no começo e chama aparecer() quando o estouro do Jogar chega nele.
# clicar nele abre a conversa (scene/ui/dialogo_hub.tscn)

const FUMACA = preload("res://scene/fumaca.tscn")
const CONTORNO = preload("res://assets/contorno.tres")

# voa (morcego, diabrete, palhaço): balança no ar
@export var voa: bool = false
# pode ser sorteado pro meio do pentagrama (cavaleiro e caveira não)
@export var pode_ir_pro_meio: bool = true
# fica no chão como gente (possuída, zumbi): a sombra nos pés e a respiração dos NPCs
@export var como_gente: bool = false
# o que ele fala quando clicam nele: cada diálogo é uma lista de falas (uma caixa cada).
# pode ter quantos quiser de cada: sorteia um. os do meio valem quando ele é o sorteado do meio do pentagrama
@export var dialogos: Array[PackedStringArray] = [PackedStringArray([""])]
@export var dialogos_meio: Array[PackedStringArray] = [PackedStringArray([""])]
# no fim do diálogo abre a seleção de fases (a caveira)
@export var abre_fases: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
var luz: PointLight2D
var tempo: float = randf() * 10.0
var y_base: float
var escala: Vector2
var escala_sprite: Vector2
var escondido: bool = false
# a luz acende forte quando ele aparece e vai voltando
var clarao: float = 0.0
# o que está desenhado no quadro, nas coordenadas do sprite (o clique e o meio usam)
var area: Rect2
# mouse em cima ou conversando: contorno branco e cresce um pouco (realce vai de 0 a 1)
var destacado: bool = false
var realce: float = 0.0
# aparecer e falar mexem nisso (a escala da cena fica em "escala")
var tamanho: Vector2 = Vector2.ONE

func _ready() -> void:
	y_base = sprite.position.y
	escala = scale
	escala_sprite = sprite.scale
	sprite.material = CONTORNO.duplicate()
	area = medir_area()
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
	luz.energy = 0.55 + 0.15 * sin(tempo * 1.5) + clarao + 0.3 * realce
	realce = move_toward(realce, 1.0 if destacado else 0.0, delta * 8.0)
	sprite.material.set_shader_parameter("contorno", destacado)
	scale = escala * tamanho * (1.0 + 0.08 * realce)
	if voa:
		sprite.position.y = y_base + roundf(sin(tempo * 2.5) * 5.0)
	if como_gente:
		# a respiração dos NPCs: estica pra cima (o pivô é o pé) de 0 a 4 px, sempre em pixel inteiro
		var pixels = roundf((sin(tempo * 2.0) + 1.0) / 2.0 * 4.0)
		var altura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_height()
		sprite.scale.y = escala_sprite.y + pixels / altura

# o retângulo do que está desenhado no quadro parado. no headless a imagem não é lida: vale o quadro inteiro
func medir_area() -> Rect2:
	var textura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var imagem = textura.get_image()
	var usado = Rect2(imagem.get_used_rect()) if imagem and not imagem.is_empty() else Rect2(Vector2.ZERO, textura.get_size())
	if sprite.flip_h:
		usado.position.x = textura.get_width() - usado.end.x
	usado.position += sprite.offset - textura.get_size() / 2.0
	return usado

# o meio do desenho, no mundo (o sorteio do meio do pentagrama e a câmera da conversa usam)
func meio() -> Vector2:
	return sprite.to_global(area.get_center())

func mouse_em_cima() -> bool:
	return area.grow(4.0).has_point(sprite.get_local_mouse_position())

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
	tamanho = Vector2.ONE * 0.2
	modulate.a = 0.0
	clarao = 2.5
	var tween = create_tween()
	tween.tween_property(self, "tamanho", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 1.0, 0.15)

# cada fala nova da conversa: amassa e estica, como quem começa a falar
func falar() -> void:
	tamanho = Vector2(1.12, 0.88)
	create_tween().tween_property(self, "tamanho", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	clarao = 0.6
