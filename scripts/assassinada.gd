extends Fantasma

@export var medo_grito: int = 25
@export var raio_grito: float = 250.0
@export var medo_enforcar: int = 60
@export var raio_enforcar: float = 250.0
@export var altura_enforcar: float = 48.0
@export_range(1.0, 2.5, 0.05) var escala_cabeca_enforcar: float = 1.55

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var altura_sprite: float = sprite.position.y
@onready var offset_sprite_y: float = sprite.offset.y

var tempo_balanco: float = randf() * TAU
var grito_aplicado: bool = false
var alvo: Npc
var caminho_puxada: Curve2D
var som_levitando: AudioStreamPlayer

func _ready() -> void:
	escala_sprite = sprite.scale
	sprite.animation_changed.connect(alinhar_animacao)
	sprite.frame_changed.connect(_on_quadro_mudou)
	sprite.animation_finished.connect(concluir_acao)
	# A sombra fica no chão, enquanto o desenho flutua como o do palhaço.
	var sombra = Node2D.new()
	sombra.draw.connect(func():
		sombra.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
		sombra.draw_circle(Vector2.ZERO, 16.0, Color(0, 0, 0, 0.35)))
	add_child(sombra)
	move_child(sombra, 0)

func _exit_tree() -> void:
	soltar_alvo()

func ocupado() -> bool:
	return sprite.animation != &"parado"

func area_de(acao: Acao) -> Dictionary:
	if acao.metodo == &"gritar":
		return area_comodo(raio_grito)
	return area_raio(raio_enforcar)

func _process(delta: float) -> void:
	super(delta)
	tempo_balanco += delta
	var y_desenho = altura_sprite + roundf(sin(tempo_balanco * 2.5) * 3.0)
	sprite.position.y = y_desenho
	var giro = sin(tempo_balanco * 5.0) * 0.12 if destino_passeio != Vector2.INF else 0.0
	sprite.rotation = lerpf(sprite.rotation, giro, minf(10.0 * delta, 1.0))
	if not (tween_pulinho and tween_pulinho.is_running()):
		var pixels = 0.0
		if not ocupado() and destino_passeio == Vector2.INF:
			pixels = roundf((sin(tempo_balanco * 2.0) + 1.0) / 2.0 * 4.0)
		sprite.scale = Vector2(escala_sprite.x, escala_sprite.y + pixels / 56.0)
	if sprite.animation == &"enforcar":
		if not alvo_valido():
			cancelar_acao()
			return
		# Primeiro puxa a vítima até os fios da própria animação, depois a levanta.
		var quadro = sprite.frame + sprite.frame_progress
		var puxada = smoothstep(0.0, 6.0, quadro)
		alvo.global_position = caminho_puxada.sample_baked(caminho_puxada.get_baked_length() * puxada)
		alvo.sprite.flip_h = alvo.global_position.x > global_position.x
		var subida = clampf((quadro - 6.0) / 6.0, 0.0, 1.0)
		var queda = clampf((30.0 - quadro) / 3.0, 0.0, 1.0)
		var altura = (altura_enforcar + sin(quadro * 2.5) * 3.0) * minf(subida, queda)
		var inchaco = lerpf(1.0, escala_cabeca_enforcar, smoothstep(7.0, 14.0, quadro) * queda)
		alvo.levitar_suspenso(altura, inchaco)
		ordenar_na_frente(y_desenho)

# O ponto de y-sort do sprite fica abaixo do pé da vítima e o offset compensa a mudança.
# A Assassinada continua na mesma altura visual e as paredes mantêm a ordenação normal.
func ordenar_na_frente(y_desenho: float) -> void:
	var ancora = maxf(0.0, to_local(alvo.global_position).y + 1.0)
	sprite.position.y = ancora
	sprite.offset.y = offset_sprite_y + (y_desenho - ancora) / sprite.scale.y

func virar_para(direcao: Vector2) -> void:
	if absf(direcao.x) > 0.1:
		sprite.flip_h = direcao.x > 0.0

# O idle está recortado e o corpo nos sheets de 64 px fica 7 px à direita do meio.
func alinhar_animacao() -> void:
	sprite.position.x = 0.0 if sprite.animation == &"parado" else (7.0 if sprite.flip_h else -7.0) * escala_sprite.x

func no_comodo() -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(npc): return no_meu_comodo(npc.global_position, raio_grito))

func gritar() -> bool:
	if ocupado():
		return false
	var pegos = no_comodo()
	if pegos.is_empty():
		onomatopeia("NINGUEM AQUI!", Color(1, 0.45, 0.55))
		return false
	var mais_perto = pegos.reduce(func(a, b): return a if global_position.distance_to(a.global_position) < global_position.distance_to(b.global_position) else b)
	virar_para(global_position.direction_to(mais_perto.global_position))
	grito_aplicado = false
	sprite.play("grito")
	return true

func assustar_com_grito() -> void:
	var pegos = no_comodo()
	var medo = medo_em_grupo(medo_grito, pegos.size())
	onomatopeia("AAAAAAH!", Color(1, 0.3, 0.4))
	GameManager.som.tocar("susto1")
	sentir_grupo(pegos)
	for npc in pegos:
		npc.tomar_susto("grito_assassinada", medo, self)
	GameManager.house.camera.tremer(4.0)
	GameManager.house.piscar_luzes(global_position, 0.35)

func enforcar() -> bool:
	if ocupado():
		return false
	var mais_perto: Npc
	var rota_puxada: Curve2D
	var distancia = raio_enforcar
	for npc in get_tree().get_nodes_in_group("npc"):
		var d = global_position.distance_to(npc.global_position)
		if d <= distancia and not is_instance_valid(npc.suspenso_por) and no_meu_comodo(npc.global_position, raio_enforcar) and ve(npc.global_position):
			var rota = preparar_puxada(npc)
			if rota == null:
				continue
			mais_perto = npc
			rota_puxada = rota
			distancia = d
	if mais_perto == null or not mais_perto.suspender(self):
		return false
	alvo = mais_perto
	caminho_puxada = rota_puxada
	virar_para(global_position.direction_to(rota_puxada.get_point_position(rota_puxada.point_count - 1)))
	sprite.rotation = 0.0
	y_sort_enabled = true
	ordenar_na_frente(sprite.position.y)
	sprite.play("enforcar")
	return true

# Procura espaço em frente aos fios do sheet e usa a malha para puxar sem atravessar paredes ou móveis.
func preparar_puxada(npc: Npc) -> Curve2D:
	var house = GameManager.house
	var lado = 1.0 if npc.global_position.x >= global_position.x else -1.0
	for desvio in [Vector2(62 * lado, 48), Vector2(-62 * lado, 48), Vector2(54 * lado, 24), Vector2(-54 * lado, 24), Vector2(48 * lado, 0), Vector2(-48 * lado, 0)]:
		var destino = house.ponto_na_casa(global_position + desvio)
		if destino.distance_to(global_position) > 80.0 or absf(destino.x - global_position.x) < 15.0 or not no_meu_comodo(destino, raio_enforcar) or not ve(destino):
			continue
		var rota = NavigationServer2D.map_get_path(get_world_2d().navigation_map, npc.global_position, destino, true, 1)
		if rota.is_empty() or rota[-1].distance_to(destino) > 2.0 or Array(rota).any(func(p): return not no_meu_comodo(p, raio_enforcar)):
			continue
		var curva = Curve2D.new()
		curva.bake_interval = 2.0
		curva.add_point(npc.global_position)
		for ponto in rota:
			if curva.get_point_position(curva.point_count - 1).distance_to(ponto) > 0.1:
				curva.add_point(ponto)
		return curva
	return null

func alvo_valido() -> bool:
	return is_instance_valid(alvo) and alvo.is_in_group("npc") and alvo.suspenso_por == self

func _on_quadro_mudou() -> void:
	if sprite.animation == &"grito" and sprite.frame >= 4 and not grito_aplicado:
		grito_aplicado = true
		assustar_com_grito()
	elif sprite.animation == &"enforcar" and sprite.frame == 6:
		if alvo_valido():
			alvo.mostrar_exclamacao("!!")
		som_levitando = GameManager.som.tocar("levitando", 2.7)
		GameManager.house.camera.tremer(3.0)

func concluir_acao() -> void:
	if sprite.animation == &"enforcar" and alvo_valido():
		var npc = alvo
		soltar_alvo()
		# O enforcamento pode causar infarto por medo em qualquer tipo de residente.
		npc.tomar_susto("enforcar", medo_enforcar, self, true)
		GameManager.som.tocar("caveira_pow")
		GameManager.house.camera.tremer(6.0)
		GameManager.house.pos.chutar(3.0)
		pulinho()
	cancelar_acao()

func cancelar_acao() -> void:
	soltar_alvo()
	sprite.play("parado")

func soltar_alvo() -> void:
	if is_instance_valid(alvo) and alvo.suspenso_por == self:
		alvo.soltar_suspensao()
	alvo = null
	if caminho_puxada != null:
		y_sort_enabled = false
		sprite.position.y = altura_sprite + roundf(sin(tempo_balanco * 2.5) * 3.0)
		sprite.offset.y = offset_sprite_y
	caminho_puxada = null
	if is_instance_valid(som_levitando):
		GameManager.som.parar(som_levitando)
	som_levitando = null

func congelar(sim: bool) -> void:
	if sim:
		cancelar_acao()
	super(sim)
