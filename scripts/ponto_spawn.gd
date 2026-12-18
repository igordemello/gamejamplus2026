extends Marker2D

# lugar fixo onde certos fantasmas podem ser colocados (ex.: grupo "armadura" pro cavaleiro)
# ou pra onde podem se teleportar (grupo "caveira", Fantasma.pontos_teleporte)

@export var raio: float = 70.0

var ocupante: Node2D
var tempo: float = 0.0

func livre() -> bool:
	return not is_instance_valid(ocupante)

# enquanto arrasta um card que só cabe nesses pontos (ou mira o teleporte de um fantasma que vai
# pra eles), mostra o desenho do fantasma em branco e meio transparente onde ele vai ficar
var silhueta: Sprite2D

func _process(delta: float) -> void:
	tempo += delta
	var card = card_que_serve()
	if card == null:
		card = teleporte_que_serve()
	if card == null:
		if silhueta:
			silhueta.hide()
		return
	if silhueta == null:
		silhueta = Sprite2D.new()
		silhueta.material = ShaderMaterial.new()
		silhueta.material.shader = preload("res://assets/alma.gdshader")
		silhueta.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		silhueta.z_index = 1
		add_child(silhueta)
	silhueta.texture = card.silhueta
	silhueta.scale = card.silhueta_escala
	silhueta.position = card.silhueta_posicao
	silhueta.offset = card.silhueta_offset
	silhueta.modulate.a = 0.3 + 0.15 * sin(tempo * 5.0)
	silhueta.show()

# mirando o Teleportar de um fantasma que vai pra este grupo: o desenho dele, como o da carta
func teleporte_que_serve():
	if not livre() or GameManager.house == null:
		return null
	var area_jogo = GameManager.house.ui.get_node("area_jogo")
	var fantasma = area_jogo.mira_fantasma
	if not is_instance_valid(fantasma) or area_jogo.mira_acao != fantasma.acao_teleporte or not is_in_group(fantasma.pontos_teleporte):
		return null
	var sprite: AnimatedSprite2D = fantasma.get_node("AnimatedSprite2D")
	var escala = fantasma.escala_raiz if fantasma.escala_raiz != Vector2.ZERO else fantasma.scale
	return {
		"silhueta": sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame),
		"silhueta_escala": sprite.scale * escala,
		"silhueta_posicao": sprite.position * escala,
		"silhueta_offset": sprite.offset,
	}

func card_que_serve():
	var viewport = get_viewport()
	if not viewport.gui_is_dragging() or not livre():
		return null
	var card = viewport.gui_get_drag_data()
	if card is Object and "pontos_spawn" in card and card.pontos_spawn != &"" and is_in_group(card.pontos_spawn):
		return card
	return null
