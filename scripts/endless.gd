extends Node

# modo endless (GameManager.endless): o jogador monta o time de fantasmas, chega uma onda de convidados
# a cada intervalo_onda e todo susto vale pontos. acaba quando a casa fica lotada por tempo demais.
# na campanha este nó se apaga sozinho.
#
# a economia é de jogo incremental, com tudo inflado e festa em cada moeda (só aqui, a campanha não muda):
# - cada moeda da campanha vale escala_moedas (saldo inicial, infarto, casa limpa); o susto rende um pouco
#   menos (moedas_por_susto) e os preços, um pouco mais (escala_precos): a partida demora mais a deslanchar
# - o multiplicador cresce a cada onda (mult_por_onda) e a cada morte (mult_por_morte) e vale pra moedas e pontos
# - sustos seguidos dentro de janela_combo fazem combo, que multiplica moedas e pontos; combo grande que acaba paga bônus
# - às vezes o ganho sai crítico (mult_critico): clarão dourado, tremida, chafariz maior
# - cada fantasma na casa rende moedas sozinho a cada intervalo_renda (preso não rende)
# - as cartas não têm limite de compras, mas cada uma sai crescimento_carta vezes mais cara;
#   habilidade trancada, crescimento_habilidade vezes a cada uma liberada
# - marcos de moedas ganhas na partida (250, 1K, 2.5K, 10K...) viram festa com chuva de moedas

# pontos por motivo, vezes o multiplicador e o combo
const PONTOS = {"susto": 100, "fuga": 1000, "morte": 3000}
const SOM = preload("res://scripts/interruptor.gd")
const COR_OURO = Color(1.0, 0.82, 0.3)
const COR_MORTE = Color(1.0, 0.6, 0.2)
const COR_RENDA = Color(0.6, 1.0, 0.8)

@export var cena_npc: PackedScene
@export var intervalo_onda: float = 300.0
# a onda n traz convidados_base + n pessoas
@export var convidados_base: int = 3
# mais gente que isso na casa por tempo_lotado segundos e a festa vira um sucesso: fim do endless
@export var lotacao: int = 20
@export var tempo_lotado: float = 15.0

@export_group("Economia")
# uma moeda da campanha vale isso no saldo inicial, no infarto e na casa limpa
@export var escala_moedas: int = 10
# o susto que sobe nível rende isso (e o bônus do combo sai disso também)
@export var moedas_por_susto: int = 8
# cartas e habilidades custam o preço da campanha vezes isso
@export var escala_precos: int = 12
@export var mult_por_onda: float = 1.5
@export var mult_por_morte: float = 1.1
@export var crescimento_carta: float = 1.5
@export var crescimento_habilidade: float = 1.5
@export_group("Combo")
# segundos (de jogo) pro próximo susto manter o combo
@export var janela_combo: float = 3.5
# cada susto do combo soma isso ao multiplicador do combo, até combo_maximo
@export var combo_por_susto: float = 0.15
@export var combo_maximo: float = 10.0
# combo que acaba com pelo menos isso paga combo² x moedas_por_susto x multiplicador / 2
@export var combo_bonus_minimo: int = 5
@export_group("Crítico")
@export var chance_critico: float = 0.08
@export var critico_por_combo: float = 0.01
@export var chance_critico_maxima: float = 0.35
@export var mult_critico: int = 5
@export_group("Renda")
@export var intervalo_renda: float = 6.0
# moedas de cada fantasma por intervalo (vezes o multiplicador), pelo tier
@export var renda_por_tier: Array[int] = [0, 3, 5, 8]

var house
var rodando: bool = false
var onda: int = 1
var falta_onda: float = 0.0
var pontos: int = 0
var contagem: Dictionary = {"susto": 0, "fuga": 0, "morte": 0}
# segundos seguidos acima da lotação
var lotado: float = 0.0
var tempo_jogo: float = 0.0
# os visuais dos convidados do começo: as ondas sorteiam entre eles
var visuais: Array = []
var tween_pontos: Tween
var tween_mult: Tween

var multiplicador: float = 1.0
var combo: int = 0
var tempo_combo: float = 0.0
# moedas de susto ganhas na partida (os marcos contam por elas) e o índice do próximo marco
var ganho_total: int = 0
var marco: int = 0
# habilidades liberadas na partida: cada uma deixa a próxima mais cara
var liberadas: int = 0
# fantasma -> segundos até render de novo
var renda: Dictionary = {}
# o número do placar corre até os pontos
var pontos_mostrados: float = 0.0
# feel, de 1 a 0: o combo pulando, o multiplicador acendendo, o clarão dourado e a tela mais saturada
var pulso_combo: float = 0.0
var pulso_mult: float = 0.0
var clarao: float = 0.0
var saturacao_flash: float = 0.0
var tempo_real: float = 0.0
# sons gerados no código (placeholder, ver LISTA_SFX.md)
var som_critico: AudioStreamWAV
var som_marco: AudioStreamWAV
var som_combo: AudioStreamWAV

func _ready() -> void:
	if not GameManager.endless:
		queue_free()
		return
	$montar_time.pronto.connect(comecar_partida)
	$montar_time.ajuda.connect(abrir_guia)
	%barra.draw.connect(desenhar_barra)
	# ka-ching (duas notas e um chiado), fanfarra subindo e a varrida do bônus de combo
	som_critico = SOM.gerar_som(0.5, func(t): return 0.3 * signf(sin(t * TAU * (1568.0 if t < 0.07 else 2093.0))) * exp(-maxf(t - 0.07, 0.0) * 7.0) + randf_range(-1.0, 1.0) * 0.12 * exp(-t * 18.0))
	som_marco = SOM.gerar_som(0.9, func(t):
		var notas = [523.0, 659.0, 784.0, 1047.0, 1319.0]
		var i = mini(int(t / 0.08), notas.size() - 1)
		return 0.25 * signf(sin(t * TAU * notas[i])) * exp(-(t - i * 0.08) * (3.0 if i == notas.size() - 1 else 10.0)))
	som_combo = SOM.gerar_som(0.4, func(t): return 0.25 * signf(sin(TAU * (600.0 * t + 1500.0 * t * t))) * exp(-t * 5.0))

# a casa chama no _ready dela: placar no lugar dos objetivos e a tela de montar o time (scene/montar_time.tscn), com o jogo pausado
func comecar(casa) -> void:
	house = casa
	falta_onda = intervalo_onda
	visuais = get_tree().get_nodes_in_group("npc").map(func(n): return n.sprite.sprite_frames)
	# o saldo inicial também é inflado
	GameManager.sustos = GameManager.SUSTOS_INICIAIS * escala_moedas
	casa.ui.sincronizar_saldos()
	casa.ui.painel_objetivos.hide()
	casa.ui.linha_relogio.hide()
	$placar.show()
	$montar_time.abrir(casa.ui.get_node("painel_fantasmas/lista").get_children(), GameManager.time_endless, recorde())
	atualizar_placar(visuais.size())
	get_tree().paused = true
	# a primeira partida do slot abre o guia (o que muda em relação à campanha) por cima do montar time
	if not GameManager.guia_endless_visto:
		abrir_guia()

# scene/guia_endless.tscn: também pelo "Como funciona?" do montar time e pelo "Como jogar" da pausa
func abrir_guia() -> void:
	$guia.abrir(self)

# time escolhido: só as cartas dele ficam no baralho
func comecar_partida(time: Array) -> void:
	GameManager.time_endless = time
	var lista = house.ui.get_node("painel_fantasmas/lista")
	for carta in lista.get_children():
		if not carta.name in time:
			lista.remove_child(carta)
			carta.queue_free()
	lista.organizar()
	get_tree().paused = false
	rodando = true
	house.ui.letreiro("VALENDO!", tela() * Vector2(0.42, 0.3))

func _process(delta: float) -> void:
	if not rodando or get_tree().paused:
		return
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	tempo_real += real
	tempo_jogo += delta
	var na_casa = get_tree().get_nodes_in_group("npc").size()
	falta_onda -= delta
	# casa vazia antes da hora: bônus pelos segundos que sobraram (pontos e um chafariz de moedas) e a próxima onda já vem
	if na_casa == 0 and falta_onda > 5.0:
		casa_limpa()
	if falta_onda <= 0.0:
		chegar_onda()
	lotado = lotado + delta if na_casa > lotacao else 0.0
	if lotado >= tempo_lotado:
		fim()
		return
	atualizar_combo(delta)
	render(delta)
	animar(real)
	atualizar_placar(na_casa)

func tela() -> Vector2:
	return get_viewport().get_visible_rect().size

func tela_pro_mundo(ponto: Vector2) -> Vector2:
	return house.get_viewport().get_canvas_transform().affine_inverse() * ponto

func digitos(n: float) -> float:
	return log(maxf(n, 1.0)) / log(10.0)

# ---------- economia

func mult_combo() -> float:
	return minf(1.0 + combo_por_susto * maxi(combo - 1, 0), combo_maximo)

# a carta comprada n vezes custa base x escala x crescimento^n
func custo_carta(base: int, comprados: int) -> int:
	return roundi(base * escala_precos * pow(crescimento_carta, comprados))

func preco_habilidade(preco: int) -> int:
	return roundi(preco * escala_precos * pow(crescimento_habilidade, liberadas))

# quanto um fantasma desse tier rende a cada intervalo_renda agora (a carta mostra)
func renda_de(tier: int) -> int:
	return roundi(renda_por_tier[clampi(tier, 0, renda_por_tier.size() - 1)] * multiplicador)

# liberou uma habilidade trancada (Fantasma.comprar): as próximas encarecem
func liberou_habilidade(pago: int, onde: Vector2) -> void:
	liberadas += 1
	Onomatopeia.soltar("-" + GameManager.numero(pago), onde + Vector2(0, -110), Color(1, 0.4, 0.35), 3.5)

func creditar(sustos: int, mortes: int) -> void:
	GameManager.sustos += sustos
	GameManager.moedas_morte += mortes
	ganho_total += sustos
	conferir_marcos()

# a casa repassa as moedas de um susto que subiu nível ou de um infarto: o combo sobe, sai o crítico (às vezes),
# o valor é inflado e as moedas saem num chafariz com o número do ganho pulando da cabeça
func ganhar_moedas(de: Vector2, sustos: int, mortes: int) -> void:
	combo += 1
	tempo_combo = janela_combo
	pulso_combo = 1.0
	var critico = randf() < minf(chance_critico + critico_por_combo * combo, chance_critico_maxima)
	var vezes = float(mult_critico if critico else 1)
	var valor_susto = roundi(sustos * moedas_por_susto * multiplicador * mult_combo() * vezes)
	var valor_morte = roundi(mortes * escala_moedas * multiplicador * vezes)
	creditar(valor_susto, valor_morte)
	var cor = COR_OURO if critico else cor_combo()
	house.ui.ganhar_moedas(de, valor_susto, valor_morte, 1.0 + minf(combo / 8.0, 2.0) + (1.5 if critico else 0.0), cor)
	var mundo = tela_pro_mundo(de)
	var tamanho = 3.0 + minf(digitos(valor_susto) * 0.5, 2.5) + (1.0 if critico else 0.0)
	Onomatopeia.soltar("+" + GameManager.numero(valor_susto), mundo + Vector2(randf_range(-30.0, 30.0), -30.0), cor, tamanho)
	if valor_morte > 0:
		Onomatopeia.soltar("+" + GameManager.numero(valor_morte), mundo + Vector2(randf_range(-30.0, 30.0), -80.0), COR_MORTE, tamanho)
	if critico:
		festa_critico(de)

# o ganho saiu multiplicado: letreiro, clarão dourado, tela saturada, tremida e o ka-ching
func festa_critico(de: Vector2) -> void:
	house.ui.letreiro("CRÍTICO! x%d" % mult_critico, de + Vector2(0, -90))
	clarao = 1.0
	saturacao_flash = 1.0
	GameManager.hitstop(0.1)
	house.camera.tremer(9.0)
	house.camera.chutar(0.06)
	house.pos.chutar(7.0)
	tocar(som_critico, -10.0, randf_range(0.95, 1.08))

# 250, 1K, 2.5K, 10K, 25K, 100K...
func valor_marco(i: int) -> int:
	return (250 if i % 2 == 0 else 1000) * int(pow(10.0, floorf(i / 2.0)))

# passou de um marco (ou de vários de uma vez: festeja o maior)
func conferir_marcos() -> void:
	var passou = -1
	while ganho_total >= valor_marco(marco):
		passou = valor_marco(marco)
		marco += 1
	if passou < 0 or house == null:
		return
	house.ui.letreiro("%s MOEDAS!" % GameManager.numero(passou), tela() * Vector2(0.5, 0.42))
	house.ui.chuva_moedas(mini(14 + 3 * marco, 40), false, COR_OURO)
	clarao = maxf(clarao, 0.7)
	saturacao_flash = 1.0
	house.camera.tremer(6.0)
	house.pos.chutar(5.0)
	tocar(som_marco, -9.0, 1.0 + 0.03 * mini(marco, 10))

# o combo esfria no tempo do jogo (na câmera lenta ele espera); acabando grande, paga o bônus
func atualizar_combo(delta: float) -> void:
	if combo == 0:
		return
	tempo_combo -= delta
	if tempo_combo <= 0.0:
		acabar_combo()

func acabar_combo() -> void:
	if combo >= combo_bonus_minimo:
		var bonus = roundi(combo * combo * moedas_por_susto * multiplicador / 2.0)
		var centro = %combo.get_global_rect().get_center()
		house.ui.letreiro("COMBO x%d! +%s" % [combo, GameManager.numero(bonus)], centro + Vector2(0, 120))
		house.ui.ganhar_moedas(centro, bonus, 0, 2.0 + minf(combo / 10.0, 2.0), cor_combo())
		saturacao_flash = maxf(saturacao_flash, 0.6)
		house.pos.chutar(4.0)
		tocar(som_combo, -11.0, 1.0 + 0.02 * mini(combo, 25))
		creditar(bonus, 0)
	combo = 0

# a cor do combo: dourado no começo, puxando pro laranja, vermelho, rosa e roxo, cada vez mais saturada
func cor_combo() -> Color:
	return Color.from_hsv(fposmod(0.13 - combo * 0.022, 1.0), clampf(0.35 + combo * 0.035, 0.35, 0.9), 1.0)

# cada fantasma na casa pinga moedas sozinho; preso (policial) não rende
func render(delta: float) -> void:
	for fantasma in renda.keys():
		if not is_instance_valid(fantasma) or not fantasma.is_in_group("fantasma"):
			renda.erase(fantasma)
	for fantasma in get_tree().get_nodes_in_group("fantasma"):
		if not renda.has(fantasma):
			renda[fantasma] = randf_range(0.4, 1.0) * intervalo_renda
		if fantasma.congelado():
			continue
		renda[fantasma] -= delta
		if renda[fantasma] > 0.0:
			continue
		renda[fantasma] += intervalo_renda
		var valor = renda_de(fantasma.tier)
		if valor <= 0:
			continue
		creditar(valor, 0)
		var centro = fantasma.global_position + fantasma.luz.position * fantasma.scale
		house.ui.ganhar_moedas(fantasma.luz.get_global_transform_with_canvas().origin, valor, 0, 0.4, COR_RENDA, 2)
		Onomatopeia.soltar("+" + GameManager.numero(valor), centro + Vector2(0, -70), COR_RENDA, 2.2)

func subir_multiplicador(fator: float) -> void:
	multiplicador *= fator
	pulso_mult = 1.0
	tween_mult = house.ui.pular(%multiplicador, tween_mult, 1.5)

# ---------- ondas, pontos e fim

# campainha, letreiro e os convidados novos entrando pela porta da frente, um atrás do outro.
# cada onda multiplica as moedas e os pontos
func chegar_onda() -> void:
	onda += 1
	falta_onda = intervalo_onda
	subir_multiplicador(mult_por_onda)
	var porta = house.ponto_fuga.global_position
	house.ui.letreiro("ONDA %d!" % onda, tela() * Vector2(0.42, 0.3))
	house.ui.letreiro("MULTIPLICADOR %s!" % GameManager.multiplicador(multiplicador), tela() * Vector2(0.42, 0.42))
	saturacao_flash = maxf(saturacao_flash, 0.7)
	Onomatopeia.soltar("DING DONG!", porta + Vector2(0, -110), Color(1, 0.95, 0.6))
	GameManager.som.tocar("objetivo")
	house.camera.lembrar_de(porta)
	for i in convidados_base + onda:
		var npc = cena_npc.instantiate()
		npc.house = house
		npc.visual = visuais.pick_random()
		house.y_sort.add_child(npc)
		npc.global_position = porta + Vector2(randf_range(-24.0, 24.0), 0.0)
		entrar(npc)
		await get_tree().create_timer(0.8, false).timeout

# esvaziou a casa antes da onda: pontos e moedas pelo tempo que sobrou, num chafariz do meio da tela
func casa_limpa() -> void:
	var sobra = int(falta_onda)
	var bonus = roundi(sobra * 100 * multiplicador)
	var moedas = roundi(sobra * escala_moedas * multiplicador / 2.0)
	pontos += bonus
	house.ui.letreiro("CASA LIMPA!", tela() * Vector2(0.42, 0.3))
	house.ui.letreiro("+%s moedas" % GameManager.numero(moedas), tela() * Vector2(0.42, 0.42))
	house.ui.ganhar_moedas(tela() * Vector2(0.5, 0.5), moedas, 0, 3.0, COR_OURO)
	clarao = maxf(clarao, 0.6)
	saturacao_flash = 1.0
	GameManager.som.tocar_ui("objetivo")
	creditar(moedas, 0)
	falta_onda = 5.0

# quem chega não fica parado na porta: assim que a navegação sincroniza, vai pra festa
func entrar(npc) -> void:
	while is_instance_valid(npc) and not npc.navigation_ready:
		await get_tree().physics_frame
	if is_instance_valid(npc):
		npc.tempo_atividade = 0.0

# a casa repassa: susto que subiu nível, fuga e infarto (vezes o multiplicador e o combo). a morte sobe o multiplicador
func pontuar(motivo: String) -> void:
	contagem[motivo] += 1
	pontos += roundi(PONTOS[motivo] * multiplicador * mult_combo())
	tween_pontos = house.ui.pular(%pontos, tween_pontos, 1.25 if motivo == "susto" else 1.45)
	if motivo == "morte":
		subir_multiplicador(mult_por_morte)

# ---------- feel

func animar(real: float) -> void:
	pulso_combo = maxf(pulso_combo - real * 3.0, 0.0)
	pulso_mult = maxf(pulso_mult - real * 1.5, 0.0)
	clarao = maxf(clarao - real * 3.0, 0.0)
	saturacao_flash = maxf(saturacao_flash - real * 1.5, 0.0)
	%clarao.color.a = 0.3 * clarao
	# a tela fica mais viva conforme o combo cresce
	house.pos.saturacao_extra = minf((mult_combo() - 1.0) * 0.1, 0.5) + 0.6 * saturacao_flash
	var cor = cor_combo()
	var caixa: Control = %combo
	caixa.modulate.a = move_toward(caixa.modulate.a, 1.0 if combo >= 2 else 0.0, real * (8.0 if combo >= 2 else 2.5))
	if combo >= 2:
		%combo_texto.text = "COMBO x%d" % combo
		%combo_mult.text = "moedas e pontos " + GameManager.multiplicador(mult_combo())
		%combo_texto.modulate = cor
	# pula a cada susto e, com combo alto, treme
	caixa.pivot_offset = caixa.size / 2.0
	caixa.scale = Vector2.ONE * (1.0 + (0.3 + 0.01 * mini(combo, 30)) * pulso_combo * cos((1.0 - pulso_combo) * 12.0))
	caixa.rotation = sin(tempo_real * 45.0) * 0.035 * minf(combo / 25.0, 1.0)
	%barra.queue_redraw()
	%multiplicador.modulate = Color.WHITE.lerp(COR_OURO, pulso_mult)
	# os pontos correm até o valor
	pontos_mostrados += (pontos - pontos_mostrados) * (1.0 - exp(-real * 8.0))
	if absf(pontos - pontos_mostrados) < 1.0:
		pontos_mostrados = pontos

# o tempo que sobra pro próximo susto manter o combo
func desenhar_barra() -> void:
	var barra: Control = %barra
	var k = clampf(tempo_combo / janela_combo, 0.0, 1.0)
	barra.draw_rect(Rect2(Vector2.ZERO, barra.size), Color(0.05, 0.04, 0.06, 0.85))
	barra.draw_rect(Rect2(Vector2(2, 2), Vector2((barra.size.x - 4.0) * k, barra.size.y - 4.0)), cor_combo())

func tocar(som: AudioStream, volume: float, tom: float) -> void:
	var player = AudioStreamPlayer.new()
	player.stream = som
	player.volume_db = volume
	player.pitch_scale = tom
	add_child(player)
	player.play()
	player.finished.connect(player.queue_free)

func atualizar_placar(na_casa: int) -> void:
	%pontos.text = GameManager.numero(roundf(pontos_mostrados))
	%multiplicador.text = "Multiplicador " + GameManager.multiplicador(multiplicador)
	%onda.text = "Onda %d" % onda
	%convidados.text = "Lotação %d/%d" % [na_casa, lotacao]
	%convidados.modulate = Color(1, 0.3, 0.3) if na_casa > lotacao - 4 else Color.WHITE
	if lotado > 0.0:
		%proxima.text = "LOTADO! Esvazie em %d" % ceili(tempo_lotado - lotado)
		%proxima.modulate = Color(1, 0.3, 0.3, 0.75 + 0.25 * sin(Time.get_ticks_msec() / 120.0))
	else:
		var falta = ceili(falta_onda)
		%proxima.text = "Onda %d (+%d) em %d:%02d" % [onda + 1, convidados_base + onda + 1, falta / 60, falta % 60]
		%proxima.modulate = Color.WHITE

# lotou: guarda o recorde e mostra a tela do fim com os pontos
func fim() -> void:
	rodando = false
	house.acabou = true
	house.pos.saturacao_extra = 0.0
	%clarao.color.a = 0.0
	house.ui.letreiro("A FESTA LOTOU!", tela() * Vector2(0.42, 0.3))
	var antes = recorde()
	GameManager.salvar_recorde_endless(house.scene_file_path, pontos)
	await get_tree().create_timer(1.5, false).timeout
	house.get_node("vitoria").mostrar_endless(pontos, onda, contagem.fuga, GameManager.mortes, tempo_jogo, pontos > antes, maxi(antes, pontos))

func recorde() -> int:
	return GameManager.recorde_da_fase(house.scene_file_path)
