extends CanvasLayer

# objetivo em andamento (tom de papel), feito (branco) e falhou (apagado)
const COR_LINHA = [Color(0.86, 0.84, 0.76), Color.WHITE, Color(0.5, 0.5, 0.5)]
const MOEDA = preload("res://scripts/moeda_voando.gd")
const SOM = preload("res://scripts/interruptor.gd")
# rastro e faíscas de cada moeda
const COR_MOEDA_SUSTO = Color(0.75, 0.95, 1.0)
const COR_MOEDA_MORTE = Color(1.0, 0.75, 0.25)

# o saldo de uma moeda no canto: o número só sobe quando a moeda voando chega no ícone
class Saldo:
	var morte: bool
	var valor: Label
	var icone: TextureRect
	var mostrado: int = 0
	var voando: int = 0
	var tween: Tween
	# tranco do ícone quando ganha ou gasta, tremida do "não tem" e o vermelho de quando gasta ou falta (1 a 0)
	var soco: float = 0.0
	var tremida: float = 0.0
	var vermelho: float = 0.0
	func _init(m: bool, linha: Control) -> void:
		morte = m
		valor = linha.get_node("valor")
		icone = linha.get_node("icone")
	func atual() -> int:
		return GameManager.moedas_morte if morte else GameManager.sustos

# linha de cima (grande): as moedas. embaixo, do mesmo tamanho do relógio: as estatísticas (sustos e mortes)
@onready var saldo_morte := Saldo.new(true, $contadores/moedas/morte)
@onready var saldo_susto := Saldo.new(false, $contadores/moedas/susto)
@onready var lbl_sustos: Label = $contadores/estatisticas/sustos/valor
@onready var lbl_mortes: Label = $contadores/estatisticas/mortes/valor
@onready var painel_objetivos: PanelContainer = $objetivos
@onready var recorte_objetivos: Control = $objetivos/margem/coluna/recorte
@onready var objetivos: VBoxContainer = $objetivos/margem/coluna/recorte/corpo
@onready var botao_objetivos: Button = $objetivos/margem/coluna/cabecalho/botao
@onready var resumo_objetivos: Label = $objetivos/margem/coluna/cabecalho/resumo
# o painel de objetivos começa aberto e se fecha sozinho depois de tempo_objetivos; toda vez que abre
# de novo (botão, tutorial) fecha depois de tempo_reaberto, e um objetivo que muda abre por tempo_aviso.
# com o mouse em cima ele não fecha. com a ficha de um npc aberta (lore) fecha, e no fim volta se estava aberto antes
@export var tempo_objetivos: float = 12.0
@export var tempo_reaberto: float = 8.0
@export var tempo_aviso: float = 6.0
var objetivos_abertos: bool = true
var restante_objetivos: float = 0.0
# 1 = aberto, 0 = só a barra do cabeçalho (anima entre os dois)
var abertura_objetivos: float = 1.0
var tween_objetivos: Tween
var na_lore: bool = false
var objetivos_antes_da_lore: bool = false
# cada linha de objetivo: 0 em andamento, 1 feito, 2 falhou (pra abrir o painel quando muda)
var estado_linhas: Dictionary = {}
# retrato de cada marcado no painel de objetivos
var retratos: Dictionary = {}

# o tempo que falta até amanhecer, embaixo dos contadores (a linha tem a ampulheta e o número)
@onready var relogio: Label = $contadores/relogio/lbl_relogio
@onready var linha_relogio: HBoxContainer = $contadores/relogio
# o poder do jogador (ímã), embaixo do relógio
@onready var poder: Control = $poder
# copiados a cada uso: o letreiro e o retrato do marcado
@onready var modelo_letreiro: Label = $modelo_letreiro
@onready var modelo_retrato: TextureRect = $objetivos/margem/coluna/recorte/corpo/retratos/modelo_retrato
var sustos_antes: int = 0
var mortes_antes: int = 0
var tween_sustos: Tween
var tween_mortes: Tween
# o tilintar sobe de tom com moedas chegando em sequência
var combo_moedas: int = 0
var ultima_moeda: int = 0
var som_ganhar: AudioStreamWAV
var som_gastar: AudioStreamWAV
var tempo_real: float = 0.0
# tela escura em volta de alguém (infarto)
@onready var foco: ColorRect = $foco
var foco_alvo: Node2D
var tween_foco: Tween
# escuridão (0 a 1) e raio do buraco claro, em fração da altura da tela
var foco_forca: float = 0.0
var foco_raio: float = 0.6

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	botao_objetivos.pressed.connect(func(): abrir_objetivos(not objetivos_abertos))
	botao_objetivos.draw.connect(func(): desenhar_seta(botao_objetivos, abertura_objetivos))
	restante_objetivos = tempo_objetivos
	mostrar_objetivos(1.0)
	for modelo in [modelo_letreiro, modelo_retrato, foco]:
		modelo.hide()
	for s in [saldo_susto, saldo_morte]:
		s.mostrado = s.atual()
	sustos_antes = GameManager.total_sustos
	mortes_antes = GameManager.mortes
	# tilintar de moeda (duas notas subindo) e o de gastar (descendo); sem arquivo ainda, ver LISTA_SFX.md
	som_ganhar = SOM.gerar_som(0.32, func(t): return 0.35 * signf(sin(t * TAU * (988.0 if t < 0.07 else 1319.0))) * exp(-maxf(t - 0.07, 0.0) * 14.0))
	som_gastar = SOM.gerar_som(0.26, func(t): return 0.3 * signf(sin(t * TAU * (1319.0 if t < 0.06 else 784.0))) * exp(-t * 12.0))
	var h = get_parent()
	$contadores/estatisticas/mortes.tooltip_text = "Mortes\nCom %d chega o policial, com %d o padre e com %d o cientista." % [h.mortes_para("policial"), h.mortes_para("padre"), h.mortes_para("cientista")]


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	tempo_real += real
	animar_saldo(saldo_morte, real, 0.0)
	animar_saldo(saldo_susto, real, 2.5)
	if GameManager.total_sustos != sustos_antes:
		tween_sustos = pular(lbl_sustos, tween_sustos, 1.3)
		sustos_antes = GameManager.total_sustos
	lbl_sustos.text = str(GameManager.total_sustos)
	if GameManager.mortes != mortes_antes:
		tween_mortes = pular(lbl_mortes, tween_mortes, 1.6)
		mortes_antes = GameManager.mortes
	lbl_mortes.text = str(GameManager.mortes)
	# fica mais vermelho conforme chega perto do último inimigo
	lbl_mortes.add_theme_color_override("font_color", Color.WHITE.lerp(Color(1, 0.15, 0.15), clampf(GameManager.mortes / float(maxi(get_parent().inimigos.keys().max(), 1)), 0.0, 1.0)))
	# no endless o painel some (o placar fica no lugar) e não pode tocar o som de objetivo
	if painel_objetivos.visible:
		atualizar_objetivos()
	atualizar_relogio()
	# o ímã vem logo embaixo dos contadores (no endless a linha do relógio some)
	poder.position.y = $contadores.get_rect().end.y + 8.0
	var lore = get_parent().get_node("lore")
	if lore.aberto != na_lore:
		na_lore = lore.aberto
		if na_lore:
			objetivos_antes_da_lore = objetivos_abertos
			abrir_objetivos(false)
		elif objetivos_antes_da_lore:
			abrir_objetivos(true)
	if objetivos_abertos:
		# com o mouse em cima não fecha: some uns instantes depois que ele sair
		if painel_objetivos.get_global_rect().has_point(get_viewport().get_mouse_position()):
			restante_objetivos = maxf(restante_objetivos, 1.5)
		restante_objetivos -= minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
		if restante_objetivos <= 0.0:
			abrir_objetivos(false)
	# o texto muda e o painel acompanha o tamanho
	mostrar_objetivos(abertura_objetivos)

	if foco and foco.visible:
		foco.material.set_shader_parameter("forca", foco_forca)
		foco.material.set_shader_parameter("raio", foco_raio)
		foco.material.set_shader_parameter("proporcao", foco.size.x / foco.size.y)
		if is_instance_valid(foco_alvo):
			var centro = foco_alvo.get_global_transform_with_canvas() * Vector2(0, -30)
			foco.material.set_shader_parameter("centro", centro / foco.size)

func mostrar_marcados(marcados: Array) -> void:
	for npc in marcados:
		var retrato: TextureRect = modelo_retrato.duplicate()
		retrato.texture = npc.sprite.sprite_frames.get_frame_texture("andar", 0)
		retrato.show()
		objetivos.get_node("retratos").add_child(retrato)
		retratos[npc] = retrato

# marcado morreu (vermelho) ou fugiu vivo (apagado)
func marcar_retrato(npc, morreu: bool) -> void:
	if retratos.has(npc):
		retratos[npc].modulate = Color(1, 0.25, 0.25, 0.7) if morreu else Color(0.4, 0.4, 0.4, 0.4)

# no último minuto o relógio fica vermelho e pulsa
func atualizar_relogio() -> void:
	var casa = get_parent()
	var falta = maxf(casa.tempo_limite - casa.tempo_partida, 0.0)
	relogio.text = "%d:%02d" % [int(ceilf(falta)) / 60, int(ceilf(falta)) % 60]
	if falta <= 60.0:
		relogio.add_theme_color_override("font_color", Color(1, 0.25, 0.25))
		linha_relogio.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 150.0)

# fechado fica só a barrinha do cabeçalho (título, resumo e botão); abre e fecha deslizando
func abrir_objetivos(abrir: bool = true, tempo: float = -1.0) -> void:
	restante_objetivos = tempo if tempo > 0.0 else tempo_reaberto
	if abrir == objetivos_abertos:
		return
	objetivos_abertos = abrir
	if tween_objetivos:
		tween_objetivos.kill()
	tween_objetivos = create_tween().set_ignore_time_scale()
	tween_objetivos.tween_method(mostrar_objetivos, abertura_objetivos, 1.0 if abrir else 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# um objetivo mudou de estado: abre sozinho um pouco (se já está aberto, só garante o tempo)
func avisar_objetivos() -> void:
	if objetivos_abertos:
		restante_objetivos = maxf(restante_objetivos, tempo_aviso)
	else:
		abrir_objetivos(true, tempo_aviso)

# t de 0 a 1: o corpo do painel encolhe (cortado, subindo e sumindo) e o resumo aparece na barra
func mostrar_objetivos(t: float) -> void:
	abertura_objetivos = t
	recorte_objetivos.visible = t > 0.0
	recorte_objetivos.custom_minimum_size.y = objetivos.get_combined_minimum_size().y * t
	# offset, não position: o corpo é ancorado e position fixaria a largura que ele tem na hora
	objetivos.offset_top = -(1.0 - t) * 18.0
	objetivos.modulate.a = t
	resumo_objetivos.modulate.a = 1.0 - t
	botao_objetivos.queue_redraw()
	# o painel só cresce sozinho: encolhe de volta ao tamanho do que sobrou
	painel_objetivos.reset_size()

# triângulo no botão: aponta pra baixo fechado (abrir) e gira pra cima aberto (fechar). a janela de moradores usa também
func desenhar_seta(botao: Button, abertura: float) -> void:
	var modo = botao.get_draw_mode()
	var cor = botao.get_theme_color("font_pressed_color" if modo in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED] else "font_hover_color" if modo == BaseButton.DRAW_HOVER else "font_color")
	botao.draw_set_transform(botao.size / 2.0, PI * abertura)
	botao.draw_colored_polygon(PackedVector2Array([Vector2(-8, -4), Vector2(8, -4), Vector2(0, 5)]), cor)

func atualizar_objetivos() -> void:
	var h = get_parent()
	var restam = get_tree().get_nodes_in_group("npc").size()
	objetivos.get_node("casa").text = "Esvaziar a casa (faltam %d)" % restam
	linha(objetivos.get_node("marcados"), ("Matar o marcado" if h.quantos_marcados == 1 else "Matar os marcados (%d/%d)" % [h.marcados_mortos, h.quantos_marcados]),
		h.objetivo_marcados, h.marcado_escapou)
	linha(objetivos.get_node("comodos"), "Assustar os cômodos juntos (%d/%d)" % [h.comodos_assustados(), h.regionsHouse.size()],
		h.objetivo_comodos, false)
	linha(objetivos.get_node("policial"), "Matar o policial" + ("" if h.policia_chamada else " (vem com %d mortes)" % h.mortes_para("policial")),
		h.objetivo_policial, false)
	# o que aparece na barra com o painel fechado
	var feitos = int(h.objetivo_marcados) + int(h.objetivo_comodos) + int(h.objetivo_policial)
	resumo_objetivos.text = "%d feito%s" % [feitos, "" if feitos == 1 else "s"] if feitos > 0 else ""

# a cor só muda quando o estado muda (e aí o painel abre pra mostrar)
func linha(lbl: Label, texto: String, feito: bool, falhou: bool) -> void:
	var estado = 1 if feito else 2 if falhou else 0
	if estado != estado_linhas.get(lbl, 0):
		estado_linhas[lbl] = estado
		lbl.add_theme_color_override("font_color", COR_LINHA[estado])
		avisar_objetivos()
		if feito:
			GameManager.som.tocar_ui("objetivo")
	if feito:
		lbl.text = texto + " - feito!"
	elif falhou:
		lbl.text = texto + " - falhou"
	else:
		lbl.text = texto

# o número cresce (ou encolhe) do meio e volta
func pular(lbl: Label, tween: Tween, tamanho: float) -> Tween:
	if tween:
		tween.kill()
	lbl.pivot_offset = lbl.size / 2.0
	tween = create_tween().set_ignore_time_scale()
	tween.tween_property(lbl, "scale", Vector2.ONE * tamanho, 0.06)
	tween.tween_property(lbl, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tween

# o número do saldo segue o GameManager (menos as moedas ainda voando): ganhou, ele e a moeda pulam e brilham;
# gastou, encolhem e piscam vermelho. a moeda parada dá uma girada de vez em quando (fase, pra não girarem juntas)
func animar_saldo(s: Saldo, real: float, fase: float) -> void:
	var atual = s.atual() - s.voando
	if atual != s.mostrado:
		var ganhou = atual > s.mostrado
		s.tween = pular(s.valor, s.tween, 1.45 if ganhou else 0.7)
		s.soco = 1.0
		if not ganhou:
			s.vermelho = 1.0
		s.mostrado = atual
	s.valor.text = str(atual)
	s.soco = maxf(s.soco - real * 2.5, 0.0)
	s.tremida = maxf(s.tremida - real * 2.5, 0.0)
	s.vermelho = maxf(s.vermelho - real * 2.0, 0.0)
	var giro = fmod(tempo_real + fase, 5.0)
	var largura = absf(cos(giro / 0.5 * PI)) if giro < 0.5 else 1.0
	var pop = 1.0 + 0.4 * s.soco * cos((1.0 - s.soco) * 14.0)
	s.icone.pivot_offset = s.icone.size / 2.0
	s.icone.scale = Vector2(maxf(largura, 0.1) * pop, pop)
	s.icone.rotation = sin(tempo_real * 50.0) * 0.25 * s.tremida
	# ganhando, a moeda acende; gastando ou sem, fica vermelha
	var cor = Color.WHITE * (1.0 + 0.8 * s.soco * (1.0 - s.vermelho))
	s.icone.modulate = Color(cor.lerp(Color(1.0, 0.3, 0.25), s.vermelho), 1.0)
	s.valor.rotation = sin(tempo_real * 50.0) * 0.12 * s.tremida
	s.valor.modulate = Color.WHITE.lerp(Color(1.0, 0.3, 0.25), maxf(s.vermelho, s.tremida))

func saldo(morte: bool) -> Saldo:
	return saldo_morte if morte else saldo_susto

# moedas que pulam de onde (posição de tela, a cabeça do npc) girando e voam uma atrás da outra até o saldo;
# o número só soma quando cada uma chega. a de morte sai primeiro, maior e mais alta
func ganhar_moedas(de: Vector2, sustos: int, mortes: int = 0) -> void:
	var n = 0
	for morte in [true, false]:
		for i in (mortes if morte else sustos):
			var s = saldo(morte)
			s.voando += 1
			var moeda = soltar_moeda(morte, de, s.icone.get_global_rect().get_center(), n * 0.09)
			moeda.alvo = s.icone
			moeda.pulo = randf_range(110.0, 150.0) if morte else randf_range(70.0, 110.0)
			moeda.lado = randf_range(-50.0, 50.0) * minf(sustos + mortes - 1, 1)
			moeda.lado_pulo = 64.0 if morte else 44.0
			moeda.ao_chegar = chegou_moeda.bind(s)
			n += 1

func chegou_moeda(s: Saldo) -> void:
	s.voando -= 1
	var agora = Time.get_ticks_msec()
	combo_moedas = mini(combo_moedas + 1, 10) if agora - ultima_moeda < 400 else 0
	ultima_moeda = agora
	tocar_moeda(som_ganhar, -14.0, (0.7 if s.morte else 1.0) * (1.0 + 0.06 * combo_moedas))

# pagou: o número já caiu, e as moedas saem pulando do saldo até onde foram gastas (a carta solta, o fantasma)
func gastar_moedas(morte: bool, quantas: int, ate: Vector2) -> void:
	var s = saldo(morte)
	for i in quantas:
		var moeda = soltar_moeda(morte, s.icone.get_global_rect().get_center(), ate, i * 0.07)
		moeda.pulo = 40.0
		moeda.lado = randf_range(-30.0, 30.0)
		moeda.duracao_voo = 0.4
		moeda.lado_chegada = 30.0
	tocar_moeda(som_gastar, -16.0, 0.8 if morte else 1.0)

# tentou pagar sem ter: o saldo treme e fica vermelho
func sem_moedas(morte: bool) -> void:
	saldo(morte).tremida = 1.0

func soltar_moeda(morte: bool, de: Vector2, ate: Vector2, atraso: float) -> Node2D:
	var moeda = MOEDA.new()
	moeda.textura = saldo(morte).icone.texture
	moeda.cor = COR_MOEDA_MORTE if morte else COR_MOEDA_SUSTO
	moeda.de = de
	moeda.ate = ate
	moeda.atraso = atraso
	add_child(moeda)
	return moeda

func tocar_moeda(som: AudioStream, volume: float, tom: float) -> void:
	var player = AudioStreamPlayer.new()
	player.stream = som
	player.volume_db = volume
	player.pitch_scale = tom
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)

# texto grande que bate na tela (posição de tela), fica um pouco e some subindo
func letreiro(texto: String, de: Vector2) -> void:
	var label: Label = modelo_letreiro.duplicate()
	label.text = texto
	label.show()
	add_child(label)
	label.size = label.get_minimum_size()
	label.pivot_offset = label.size / 2.0
	label.position = de - label.size / 2.0
	label.rotation = randf_range(-0.12, 0.12)
	label.scale = Vector2(3.0, 3.0)
	label.modulate.a = 0.0
	var tween = label.create_tween().set_ignore_time_scale()
	tween.tween_property(label, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(label, "modulate:a", 1.0, 0.1)
	tween.tween_interval(0.9)
	tween.tween_property(label, "position:y", label.position.y - 30.0, 0.35).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(label.queue_free)

# escurece a tela em volta de alguém, fechando até o raio (fração da altura da tela)
# o foco é o primeiro filho: fica por baixo do resto da interface
func focar(alvo: Node2D, raio: float) -> void:
	foco_alvo = alvo
	foco.show()
	if tween_foco:
		tween_foco.kill()
	tween_foco = create_tween().set_parallel().set_ignore_time_scale()
	tween_foco.tween_property(self, "foco_forca", 0.65, 0.25)
	tween_foco.tween_property(self, "foco_raio", raio, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func desfocar() -> void:
	if not foco.visible:
		return
	if tween_foco:
		tween_foco.kill()
	tween_foco = create_tween().set_parallel().set_ignore_time_scale()
	tween_foco.tween_property(self, "foco_forca", 0.0, 0.5)
	tween_foco.tween_property(self, "foco_raio", 0.6, 0.5)
	tween_foco.chain().tween_callback(foco.hide)
