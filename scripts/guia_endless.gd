extends CanvasLayer

# o guia da Infinitude: páginas de papel com o que muda em relação à campanha (embaixo de cada uma, em
# tom apagado, como é na campanha). abre sozinho na primeira partida do slot, por cima do montar time,
# e de novo pelo "Como funciona?" do montar time ou pelo "Como jogar" da pausa.
# os números vêm dos exports do endless, então o texto acompanha o balanceamento.
# pausa o jogo enquanto está aberto e, ao fechar, devolve a pausa como estava (no montar time ela continua)

signal fechou

# [título, o que vale na Infinitude, como é na campanha]
var paginas: Array = []
var pagina: int = 0
var aberto: bool = false
var estava_pausado: bool = false
var tween_painel: Tween
var tween_texto: Tween

func _ready() -> void:
	hide()
	%proximo.pressed.connect(avancar)
	%voltar.pressed.connect(voltar)
	%pular.pressed.connect(fechar)

func abrir(endless) -> void:
	montar_paginas(endless)
	if not aberto:
		estava_pausado = get_tree().paused
	aberto = true
	get_tree().paused = true
	show()
	%progresso.max_value = paginas.size()
	%progresso.value = 0.0
	# o papel cai na mesa: cresce passando do ponto, com um giro pequeno, e o fundo escurece
	var painel: Control = $painel
	painel.pivot_offset = painel.size / 2.0
	painel.scale = Vector2.ONE * 0.6
	painel.rotation = deg_to_rad(-4.0)
	painel.modulate.a = 0.0
	$fundo.modulate.a = 0.0
	if tween_painel:
		tween_painel.kill()
	tween_painel = create_tween().set_parallel().set_ignore_time_scale()
	tween_painel.tween_property($fundo, "modulate:a", 1.0, 0.25)
	tween_painel.tween_property(painel, "modulate:a", 1.0, 0.15)
	tween_painel.tween_property(painel, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween_painel.tween_property(painel, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	GameManager.som.tocar_ui("carta_pegar")
	mostrar(0, 0)

func montar_paginas(e) -> void:
	var mortes: Array = e.house.inimigos.keys() if e.house else [2, 4, 6]
	mortes.sort()
	var quando = str(mortes[0]) if mortes.size() == 1 else ", ".join(mortes.slice(0, -1).map(str)) + " e " + str(mortes[-1])
	paginas = [
		["A festa não acaba",
			"Na Infinitude não tem vitória: segure a festa o máximo que der e faça a maior pontuação. O recorde de cada mapa fica salvo no seu save, mesmo se sair pelo menu de pausa.",
			"você esvazia a casa, cumpre um objetivo e ganha um rank no fim da noite."],
		["Monte seu time",
			"Antes de começar, escolha %d fantasmas: só eles ficam na loja, e todos já vêm liberados. As cartas não acabam, mas cada compra deixa a próxima mais cara, e cada habilidade liberada encarece as outras." % e.get_node("montar_time").tamanho_time,
			"a loja tem todos os fantasmas, alguns travados até as primeiras mortes, e cada carta tem poucos usos."],
		["Ondas e lotação",
			"A cada %d minutos chega uma onda de convidados pela porta, cada vez maior. Se a casa passar de %d pessoas por %d segundos seguidos, a festa lota e a partida acaba. Esvaziou antes da onda? CASA LIMPA: bônus pelo tempo que sobrou, e a próxima vem logo." % [roundi(e.intervalo_onda / 60.0), e.lotacao, roundi(e.tempo_lotado)],
			"só tem os convidados do começo e a noite acaba quando o relógio chega no amanhecer."],
		["Moedas infladas",
			"Os valores são bem maiores e só crescem: cada onda multiplica moedas e pontos por %s, e cada infarto por %s. Sustos em sequência fazem COMBO, às vezes o ganho sai CRÍTICO x%d, e cada marco de moedas vira festa." % [decimal(e.mult_por_onda), decimal(e.mult_por_morte), e.mult_critico],
			"cada susto vale 1 moeda e cada infarto 1 de morte, sem multiplicador."],
		["Renda passiva",
			"Cada fantasma na casa rende moedas sozinho a cada %d segundos, sem precisar assustar ninguém. Quanto ele rende está escrito na carta, embaixo do preço, e sobe junto com o multiplicador. Fantasma preso não rende." % roundi(e.intervalo_renda),
			"só os sustos e os infartos dão moedas."],
		["Pontos e inimigos",
			"Susto que sobe nível vale %s pontos, fuga %s e infarto %s, tudo vezes o multiplicador e o combo. O policial, o padre e o cientista chegam com %s mortes, mas sem a fraqueza deles no time eles nunca saem e ocupam lugar na lotação." % [milhar(e.PONTOS.susto), milhar(e.PONTOS.fuga), milhar(e.PONTOS.morte), quando],
			"não há pontos, e matar o policial é um dos objetivos."],
	]

# 1.5 -> "1,5"
func decimal(v: float) -> String:
	return String.num(v, 2).replace(".", ",")

# 3000 -> "3.000"
func milhar(n: int) -> String:
	var s = str(n)
	var resto = ""
	while s.length() > 3:
		resto = "." + s.right(3) + resto
		s = s.left(-3)
	return s + resto

# direcao: 1 avançou, -1 voltou, 0 abriu
func mostrar(i: int, direcao: int) -> void:
	pagina = i
	var p = paginas[i]
	var ultima = i == paginas.size() - 1
	%contagem.text = "Infinitude %d/%d" % [i + 1, paginas.size()]
	%titulo.text = p[0]
	%texto.text = p[1]
	%campanha.text = "Na campanha: " + p[2]
	%voltar.disabled = i == 0
	%proximo.text = "Bora jogar!" if ultima else "Próximo"
	%pular.visible = not ultima
	# o texto se escreve rápido, o "na campanha" aparece depois e a barra anda
	if tween_texto:
		tween_texto.kill()
	%titulo.modulate.a = 0.0
	%texto.visible_ratio = 0.0
	%campanha.modulate.a = 0.0
	tween_texto = create_tween().set_ignore_time_scale()
	tween_texto.tween_property(%titulo, "modulate:a", 1.0, 0.15)
	tween_texto.parallel().tween_property(%progresso, "value", float(i + 1), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween_texto.tween_property(%texto, "visible_ratio", 1.0, clampf(p[1].length() * 0.004, 0.3, 0.8))
	tween_texto.tween_property(%campanha, "modulate:a", 1.0, 0.25)
	if direcao != 0:
		# virar a página: o papel dá um tranco pro lado em que andou
		var painel: Control = $painel
		painel.pivot_offset = painel.size / 2.0
		painel.rotation = deg_to_rad(1.5 * direcao)
		painel.scale = Vector2.ONE * 1.03
		if tween_painel:
			tween_painel.kill()
		tween_painel = create_tween().set_parallel().set_ignore_time_scale()
		tween_painel.tween_property(painel, "rotation", 0.0, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tween_painel.tween_property(painel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		GameManager.som.tocar_ui("hover_carta")

func escrevendo() -> bool:
	return tween_texto != null and tween_texto.is_running()

# no meio do texto, o primeiro clique mostra a página inteira; depois passa
func avancar() -> void:
	if escrevendo():
		completar()
		return
	if pagina < paginas.size() - 1:
		mostrar(pagina + 1, 1)
	else:
		fechar()

func voltar() -> void:
	if pagina > 0:
		mostrar(pagina - 1, -1)

func completar() -> void:
	tween_texto.kill()
	%titulo.modulate.a = 1.0
	%texto.visible_ratio = 1.0
	%campanha.modulate.a = 1.0
	%progresso.value = float(pagina + 1)

func fechar() -> void:
	if not aberto:
		return
	aberto = false
	GameManager.marcar_guia_endless()
	GameManager.som.tocar_ui("vush")
	get_tree().paused = estava_pausado
	if tween_texto:
		tween_texto.kill()
	if tween_painel:
		tween_painel.kill()
	tween_painel = create_tween().set_parallel().set_ignore_time_scale()
	tween_painel.tween_property($fundo, "modulate:a", 0.0, 0.2)
	tween_painel.tween_property($painel, "modulate:a", 0.0, 0.2)
	tween_painel.tween_property($painel, "scale", Vector2.ONE * 0.85, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween_painel.chain().tween_callback(hide)
	fechou.emit()

# o Esc fecha o guia e não chega na pausa nem no montar time (que estão depois na ordem de entrada)
func _input(event: InputEvent) -> void:
	if not aberto:
		return
	if event.is_action_pressed("ui_cancel"):
		fechar()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		avancar()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		voltar()
		get_viewport().set_input_as_handled()
