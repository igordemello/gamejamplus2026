extends Control

# uma carta na tela de montar o time do endless. é uma cópia só do desenho da carta do baralho:
# chega voando, flutua, inclina pro lado do mouse, pula quando entra no time e brilha na cor do tipo.
# o clique e o hover são deste nó, que não se mexe; quem se mexe é a carta dentro dele

signal clicada

const ESCALA = 0.55
# mola da carta: quanto puxa pro lugar e quanto segura (menos amortecimento = mais quique)
const MOLA = 240.0
const AMORTECIMENTO = 17.0

var carta: Button
var nome: StringName
var icone: Texture2D
var cor: Color
var marcada: bool = false
# o time encheu e ela ficou de fora
var apagada: bool = false
var mouse_em_cima: bool = false
# atraso da entrada: as cartas chegam uma atrás da outra
var espera: float = 0.0
var saindo: bool = false
var fase: float = randf() * TAU
var tempo: float = 0.0
var vel: Vector2 = Vector2.ZERO
var vel_giro: float = 0.0
var escala: float = ESCALA
var vel_escala: float = 0.0
# o "não" quando o time já está cheio
var tremida: float = 0.0
var arte: Control
var arte_base: Vector2
var tween_arte: Tween
# a carta do baralho de onde saiu a cópia: ela sabe os quadros da animação do fantasma
var origem: Button
var tempo_animacao: float = 0.0

func montar(original: Button, atraso: float) -> void:
	origem = original
	nome = original.name
	icone = original.icone
	cor = Fantasma.COR_TIPO[original.tipo]
	carta = original.duplicate()
	carta.set_script(null)
	for no in [carta] + carta.find_children("*", "Control", true, false):
		no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carta.disabled = false
	carta.scale = Vector2.ONE * ESCALA
	carta.pivot_offset = carta.size / 2.0
	# começa lá embaixo, onde fica o baralho, e vem voando
	carta.position = Vector2(randf_range(-400.0, 400.0), 900.0)
	carta.rotation = randf_range(-0.8, 0.8)
	add_child(carta)
	arte = carta.get_node("arte")
	arte_base = arte.position
	custom_minimum_size = carta.size * ESCALA
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	espera = atraso
	mouse_entered.connect(entrou)
	mouse_exited.connect(func(): mouse_em_cima = false)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicada.emit()

# o fantasma da arte dá um pulinho elástico
func entrou() -> void:
	mouse_em_cima = true
	if saindo or espera > 0.0:
		return
	GameManager.som.tocar_ui("hover_carta")
	if tween_arte:
		tween_arte.kill()
	arte.pivot_offset = arte.size / 2.0
	arte.scale = Vector2(1.3, 0.75)
	tween_arte = create_tween()
	tween_arte.tween_property(arte, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	var dt = minf(delta, 0.05)
	tempo += dt
	if espera > 0.0:
		espera -= dt
		if espera <= 0.0:
			GameManager.som.tocar_ui("hover_carta")
		return
	if saindo:
		return
	# alvo: no meio do espaço, flutuando de leve
	var alvo = size / 2.0 - carta.pivot_offset + Vector2(0.0, sin(tempo * 1.7 + fase) * 4.0)
	var alvo_giro = sin(tempo * 1.1 + fase) * 0.015
	var alvo_escala = ESCALA
	var mouse = Vector2.ZERO
	if marcada:
		alvo.y -= 18.0
		alvo_escala *= 1.04
	elif apagada:
		alvo_escala *= 0.93
	if mouse_em_cima:
		# de -1 a 1 dentro da carta: ela inclina pro mouse e a arte anda junto (parece 3D)
		mouse = ((get_local_mouse_position() / size - Vector2(0.5, 0.5)) * 2.0).clamp(-Vector2.ONE, Vector2.ONE)
		alvo.y -= 14.0
		alvo_escala *= 1.1
		alvo_giro = mouse.x * 0.08
	tremida = move_toward(tremida, 0.0, dt * 2.5)
	alvo_giro += sin(tempo * 45.0) * tremida * 0.2

	vel += (alvo - carta.position) * MOLA * dt
	vel *= exp(-AMORTECIMENTO * dt)
	carta.position += vel * dt
	vel_giro += (alvo_giro - carta.rotation) * MOLA * dt
	vel_giro *= exp(-AMORTECIMENTO * dt)
	carta.rotation += vel_giro * dt
	vel_escala += (alvo_escala - escala) * MOLA * dt
	vel_escala *= exp(-AMORTECIMENTO * dt)
	escala += vel_escala * dt
	carta.scale = Vector2.ONE * escala

	arte.position = arte.position.lerp(arte_base + mouse * Vector2(14.0, 8.0), minf(dt * 12.0, 1.0))
	# com o mouse em cima o fantasma da arte se mexe; saiu, volta pro ícone
	if mouse_em_cima:
		arte.texture = origem.quadro(tempo_animacao)
		tempo_animacao += dt
	elif tempo_animacao > 0.0:
		tempo_animacao = 0.0
		arte.texture = icone
	var luz = 1.0 if marcada or mouse_em_cima else (0.4 if apagada else 0.78)
	carta.modulate = carta.modulate.lerp(Color(luz, luz, luz * 1.05), minf(dt * 10.0, 1.0))
	z_index = 2 if mouse_em_cima else (1 if marcada else 0)
	queue_redraw()

# a aura fica por trás da carta (o nó desenha antes dos filhos), inclinada junto com ela
func _draw() -> void:
	if espera > 0.0 or saindo or not (marcada or mouse_em_cima):
		return
	draw_set_transform_matrix(carta.get_transform())
	var borda = Rect2(Vector2.ZERO, carta.size)
	if marcada:
		var pulso = 0.8 + 0.2 * sin(tempo * 5.0 + fase)
		# em degraus, no estilo pixel do jogo
		for i in 4:
			draw_rect(borda.grow(14.0 + i * 12.0), Color(cor.lightened(0.25), 0.2 * pulso))
		draw_rect(borda.grow(7.0), cor.lightened(0.45), false, 7.0)
	else:
		draw_rect(borda.grow(7.0), Color(0.86, 0.84, 0.76, 0.6), false, 5.0)

# meio da carta, na tela
func centro() -> Vector2:
	return carta.get_global_transform() * (carta.size / 2.0)

func marcar(sim: bool) -> void:
	marcada = sim
	if sim:
		# carimbo: incha, gira um pouco, pula e pisca na cor do tipo
		vel_escala += 2.2
		vel_giro += randf_range(-3.0, 3.0)
		vel.y -= 350.0
		piscar()
	else:
		vel.y += 250.0
		vel_escala -= 0.8

func piscar() -> void:
	var brilho = carta.get_node("brilho")
	if brilho.material == null:
		brilho.material = CanvasItemMaterial.new()
		brilho.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	brilho.show()
	brilho.modulate = Color(cor.lightened(0.5), 0.9)
	var tween = create_tween()
	tween.tween_property(brilho, "modulate:a", 0.0, 0.35)
	tween.tween_callback(brilho.hide)

func negar() -> void:
	tremida = 1.0

# o time fechou: as cartas dele pulam em fila
func pular(atraso: float) -> void:
	create_tween().tween_callback(func():
		vel.y -= 500.0
		vel_escala += 0.8).set_delay(atraso)

# começar: as do time sobem um tiquinho e mergulham pro baralho; as outras caem girando e somem
func sair(atraso: float) -> void:
	saindo = true
	queue_redraw()
	var y = carta.position.y
	var tween = create_tween()
	tween.tween_interval(atraso)
	if marcada:
		tween.tween_property(carta, "position:y", y - 40.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(carta, "position:y", y + 1100.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	else:
		tween.tween_property(carta, "position:y", y + 700.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(carta, "rotation", randf_range(-1.2, 1.2), 0.6)
		tween.parallel().tween_property(carta, "modulate:a", 0.0, 0.5)
