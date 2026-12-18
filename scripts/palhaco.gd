extends Fantasma

@export var duracao_musica: float = 8.0
# quanto os sustos no cômodo ficam mais fortes enquanto a música toca (a House lê isso)
@export var intensidade_musica: float = 1.5
# segundos entre uma nota e outra subindo em volta dele
@export var intervalo_notas: float = 0.25
@export var duracao_nota: float = 1.4
# as imagens das notas (cada uma sorteia uma) e quanto elas aparecem: bem fracas, pra não poluir
@export var texturas_notas: Array[Texture2D] = [preload("res://assets/UI/NoteParticle0.png"), preload("res://assets/UI/NoteParticle1.png")]
@export var opacidade_notas: float = 0.35

@export var raio_balao: float = 250.0
@export var medo_balao: int = 43

# se repartir ao meio: o corpo abre em duas metades com uma bocarra no meio, assusta o cômodo todo e
# puxa a pessoa mais perto pra dentro (pelo estômago), que leva mais susto e fica presa um tempo
@export var medo_repartir: int = 30
@export var medo_engolir: int = 45
@export var tempo_engolido: float = 5.0
# no corredor, que não é cômodo, vale esse raio
@export var raio_repartir: float = 250.0
# quanto cada metade se afasta do meio, aberta (pixels da arte)
@export var abertura_metades: float = 24.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var notas: Node2D = $notas
# o arquivo e o volume vêm do som.gd
@onready var musica: AudioStreamPlayer2D = $musica
@onready var altura_sprite: float = sprite.position.y

# cômodo onde a música está tocando
var comodo_musica: String = ""
var tempo_musica: float = 0.0
var tempo_balanco: float = 0.0
var proxima_nota: float = 0.0
# cada nota é [posição, idade, textura]
var lista_notas: Array = []
var alvo: Npc
var som_inflando: AudioStreamPlayer
# repartido: as metades (0 fechado, 1 aberto), quem está lá dentro e por quanto tempo ainda
var repartido: bool = false
var abertura: float = 0.0
var engolido: Npc
var tempo_engolindo: float = 0.0
# as duas metades do quadro atual (no lugar do sprite) e a bocarra, no ysort logo atrás de quem é engolido
var metades: Node2D
var boca: Node2D

func _ready() -> void:
	escala_sprite = sprite.scale
	sprite.frame_changed.connect(_on_quadro_mudou)
	sprite.animation_finished.connect(sprite.play.bind("parado"))
	notas.draw.connect(_desenhar_notas)
	notas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	metades = Node2D.new()
	metades.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	metades.scale = sprite.scale
	metades.draw.connect(_desenhar_metades)
	metades.hide()
	add_child(metades)
	for acao in acoes:
		if acao.metodo == &"repartir" and acao.icone == null:
			acao.icone = icone_repartir()

func _exit_tree() -> void:
	if is_instance_valid(boca):
		boca.queue_free()

func area_de(acao: Acao) -> Dictionary:
	match acao.metodo:
		&"musica_de_circo":
			return area_comodo()
		&"repartir":
			return area_comodo(raio_repartir)
	return area_raio(raio_balao)

func ocupado() -> bool:
	return sprite.animation == &"balao" or repartido

func _process(delta: float) -> void:
	super(delta)
	if repartido:
		segurar_engolido(delta)
		metades.position = sprite.position
		metades.queue_redraw()
		if is_instance_valid(boca):
			boca.queue_redraw()

	# flutua devagar; com música, dança de um lado pro outro; passeando, balança como o zumbi
	tempo_balanco += delta
	sprite.position.y = altura_sprite + roundf(sin(tempo_balanco * 2.5) * 3.0)
	var giro = 0.0
	if tempo_musica > 0.0:
		giro = sin(tempo_balanco * 9.0) * 0.15
	elif destino_passeio != Vector2.INF:
		giro = sin(tempo_balanco * 5.0) * 0.12
	sprite.rotation = lerpf(sprite.rotation, giro, minf(10.0 * delta, 1.0))

	if tempo_musica > 0.0:
		tempo_musica -= delta
		proxima_nota -= delta
		if proxima_nota <= 0.0:
			proxima_nota = intervalo_notas
			# dos lados, pra não tampar a cara dele
			lista_notas.append([Vector2(randf_range(40.0, 130.0) * [-1, 1].pick_random(), randf_range(-110.0, 10.0)), 0.0, texturas_notas.pick_random()])
		if tempo_musica <= 0.0:
			remove_from_group("musica")
			create_tween().set_ignore_time_scale().tween_property(musica, "volume_linear", 0.001, 0.4).finished.connect(musica.stop)

	for nota in lista_notas:
		nota[1] += delta
	lista_notas = lista_notas.filter(func(nota): return nota[1] < duracao_nota)
	notas.queue_redraw()

# música de circo no cômodo dele: todo susto lá dentro fica mais forte por um tempo
func musica_de_circo() -> bool:
	comodo_musica = GameManager.house.comodo_em(global_position)
	tempo_musica = duracao_musica
	proxima_nota = 0.0
	add_to_group("musica")
	musica.play(GameManager.som.preparar(musica, "musica_palhaco"))
	onomatopeia("LA LA LA", Color(1, 0.8, 0.4))
	return true

# a cabeça incha até virar aquela boca enorme e assusta quem está mais perto
func balao() -> bool:
	if sprite.animation == &"balao":
		return false
	var npc = npc_mais_perto()
	if npc == null or global_position.distance_to(npc.global_position) > raio_balao:
		return false
	alvo = npc
	sprite.play("balao")
	som_inflando = GameManager.som.tocar("balao_inflando")
	return true

# o susto sai no último quadro, com a boca toda aberta
func _on_quadro_mudou() -> void:
	if sprite.animation != &"balao" or sprite.frame != sprite.sprite_frames.get_frame_count("balao") - 1:
		return
	if is_instance_valid(alvo):
		onomatopeia("POP!", Color(1, 0.45, 0.55))
		alvo.tomar_susto("balao", medo_balao, self)
	alvo = null
	GameManager.som.parar(som_inflando, 0.05)
	GameManager.som.tocar("balao_estourando")
	GameManager.house.camera.tremer(5.0)
	var tween = create_tween()
	tween.tween_property(sprite, "scale", escala_sprite * 1.3, 0.06)
	tween.tween_property(sprite, "scale", escala_sprite, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# notas subindo, balançando e sumindo, em 2x e em pixel inteiro (o nó tem filtro nearest)
func _desenhar_notas() -> void:
	for nota in lista_notas:
		var textura: Texture2D = nota[2]
		if textura == null:
			continue
		var vida = nota[1] / duracao_nota
		var alfa = minf(vida * 5.0, 1.0) * (1.0 - vida) * opacidade_notas
		var p = (nota[0] + Vector2(sin(nota[1] * 6.0) * 6.0, -vida * 50.0)).round()
		var tamanho = textura.get_size() * 2.0
		notas.draw_texture_rect(textura, Rect2(p - tamanho / 2.0, tamanho), false, Color(1, 1, 1, alfa))

# ---------- Se repartir ao meio
# treme rasgando e abre ao meio (abrir_corpo); sem ninguém no cômodo nem começa
func repartir() -> bool:
	if ocupado():
		return false
	if no_comodo().is_empty():
		onomatopeia("NINGUEM AQUI!", Color(1, 0.45, 0.55))
		return false
	repartido = true
	var tween = create_tween()
	for i in 6:
		tween.tween_property(sprite, "position:x", 2.0 if i % 2 == 0 else -2.0, 0.04)
	tween.tween_property(sprite, "position:x", 0.0, 0.03)
	tween.tween_callback(abrir_corpo)
	return true

# quem está no cômodo dele (no corredor, perto e sem parede no meio)
func no_comodo() -> Array:
	return get_tree().get_nodes_in_group("npc").filter(func(npc): return no_meu_comodo(npc.global_position, raio_repartir))

# o corpo racha: as metades se abrem com a bocarra no meio, todo mundo do cômodo se assusta
# e o mais perto é puxado pra dentro
func abrir_corpo() -> void:
	sprite.hide()
	metades.show()
	var house = GameManager.house
	boca = Node2D.new()
	boca.draw.connect(_desenhar_boca)
	# um pouco acima dele: no ysort fica atrás de quem é engolido, que fica atrás das metades
	boca.position = house.y_sort.to_local(global_position + Vector2(0, -4))
	house.y_sort.add_child(boca)
	create_tween().tween_property(self, "abertura", 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	onomatopeia("CRAAACK!", Color(1, 0.3, 0.35))
	var som = GameManager.som.tocar("caveira_mordida")
	if som:
		som.pitch_scale = 0.6
	house.camera.tremer(7.0)
	house.camera.chutar(0.04)
	house.pos.chutar(5.0)
	GameManager.hitstop(0.08)

	var pegos = no_comodo()
	var medo = medo_em_grupo(medo_repartir, pegos.size())
	sentir_grupo(pegos)
	for npc in pegos:
		npc.tomar_susto("repartir", medo, self)
	# o mais perto que ainda dá pra puxar (quem infartou ou fugiu no susto fica de fora; inimigo e
	# preso pelo ímã também)
	var presa: Npc = null
	for npc in no_comodo():
		if npc.atraido or npc.is_in_group("inimigo") or is_instance_valid(npc.suspenso_por):
			continue
		if presa == null or global_position.distance_to(npc.global_position) < global_position.distance_to(presa.global_position):
			presa = npc
	if presa == null:
		get_tree().create_timer(0.6, false).timeout.connect(fechar_corpo)
		return
	engolido = presa
	presa.atordoar(tempo_engolido + 1.0)
	var puxada = create_tween()
	puxada.tween_property(presa, "global_position", dentro(), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	puxada.tween_callback(engoliu)

# onde fica quem foi engolido: logo atrás dele (no ysort, entre a bocarra e as metades)
func dentro() -> Vector2:
	return global_position + Vector2(0, -2)

# chegou dentro: leva o susto a mais, as metades fecham em volta e ele fica preso
func engoliu() -> void:
	if not is_instance_valid(engolido) or not engolido.is_in_group("npc"):
		cuspir()
		return
	engolido.tomar_susto("engolido", medo_engolir, self)
	# depois do susto: subir de nível manda correr, mas preso ele só corre quando sair
	engolido.atordoar(tempo_engolido)
	tempo_engolindo = tempo_engolido
	onomatopeia("GLUP!", Color(1, 0.45, 0.55))
	var som = GameManager.som.tocar("geleia_nhac")
	if som:
		som.pitch_scale = 0.7
	GameManager.house.camera.tremer(6.0)
	GameManager.hitstop(0.06)

# preso lá dentro: as metades mastigam devagar; acabou o tempo (ou infartou, ou soltou), cospe
func segurar_engolido(delta: float) -> void:
	if tempo_engolindo <= 0.0:
		return
	tempo_engolindo -= delta
	abertura = 0.5 + 0.08 * sin(tempo_balanco * 9.0)
	if not is_instance_valid(engolido) or not engolido.is_in_group("npc") or engolido.tempo_stun <= 0.0 or tempo_engolindo <= 0.0:
		cuspir()
		return
	engolido.global_position = dentro()

# abre de novo e solta a pessoa pra frente (ela sai correndo se o susto subiu o nível), depois fecha
func cuspir() -> void:
	tempo_engolindo = 0.0
	var npc = engolido
	engolido = null
	if is_instance_valid(npc) and npc.is_in_group("npc"):
		npc.atordoar(0.0)
		var fora = GameManager.house.ponto_na_casa(global_position + Vector2(0, 40))
		npc.create_tween().tween_property(npc, "global_position", fora, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		onomatopeia("PTUI!", Color(1, 0.45, 0.55))
	var tween = create_tween()
	tween.tween_property(self, "abertura", 1.0, 0.1)
	tween.tween_interval(0.15)
	tween.tween_callback(fechar_corpo)

# as metades voltam a ser um palhaço só
func fechar_corpo() -> void:
	var tween = create_tween()
	tween.tween_property(self, "abertura", 0.0, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		repartido = false
		metades.hide()
		sprite.show()
		if is_instance_valid(boca):
			boca.queue_free()
		pulinho()
		GameManager.som.tocar("balao_estourando")
		GameManager.house.camera.tremer(3.0))

# as duas metades do quadro atual, cada uma girando pra fora a partir do pé, e os dentes na beira do corte
func _desenhar_metades() -> void:
	var textura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var tamanho = textura.get_size()
	var meio = tamanho.x / 2.0
	var pivo = Vector2(0, tamanho.y * 0.35)
	for lado in [-1.0, 1.0]:
		var giro = Transform2D(lado * abertura * 0.22, Vector2(lado * abertura * abertura_metades, 0.0) + pivo) * Transform2D(0.0, -pivo)
		metades.draw_set_transform_matrix(giro)
		var destino = Rect2(Vector2(-meio if lado < 0.0 else 0.0, -tamanho.y / 2.0), Vector2(meio, tamanho.y))
		metades.draw_texture_rect_region(textura, destino, Rect2(0.0 if lado < 0.0 else meio, 0.0, meio, tamanho.y))
		# dentes brancos na beira de dentro, apontando pro meio
		if abertura > 0.05:
			for i in 5:
				var y = -tamanho.y * 0.28 + i * tamanho.y * 0.12
				var ponta = Vector2(-lado * 5.0 * abertura, y + 2.5)
				metades.draw_colored_polygon(PackedVector2Array([Vector2(0, y), Vector2(0, y + 5.0), ponta]), Color(0.95, 0.92, 0.85))
	metades.draw_set_transform_matrix(Transform2D.IDENTITY)

# a bocarra entre as metades: vermelho-escuro com o fundo preto, do tamanho da abertura
func _desenhar_boca() -> void:
	var largura = abertura * abertura_metades * sprite.scale.x * 1.6
	if largura < 1.0:
		return
	var centro = boca.to_local(global_position + (sprite.position + Vector2(0, 4)) * scale)
	var altura = 34.0 * sprite.scale.y
	for camada in [[1.0, Color(0.45, 0.03, 0.08)], [0.6, Color(0.08, 0.0, 0.02)]]:
		var pontos = PackedVector2Array()
		for i in 24:
			pontos.append(centro + Vector2.from_angle(TAU * i / 24.0) * Vector2(largura, altura) * camada[0])
		boca.draw_colored_polygon(pontos, camada[1])

static var textura_repartir: ImageTexture

# o palhaço rachado ao meio com a boca de dentes no meio, em pixel (não tem arte própria)
static func icone_repartir() -> ImageTexture:
	if textura_repartir == null:
		textura_repartir = icone_pixel([
			"...PPP..PPP...",
			"..PPPP..PPPP..",
			".PPPPW..WPPPP.",
			".PKPP.RR.PPKP.",
			"PPPPW.RR.WPPPP",
			"PPPP..RR..PPPP",
			"PPPPW.RR.WPPPP",
			"PPPP..RR..PPPP",
			"PPPPW.RR.WPPPP",
			".PPP..RR..PPP.",
			".PPPW....WPPP.",
			"..PPP....PPP..",
			"...PP....PP...",
			"..............",
		], {"P": Color(0.86, 0.84, 0.76), "W": Color.WHITE, "R": Color(0.8, 0.12, 0.18), "K": Color(0.1, 0.05, 0.08)})
	return textura_repartir
