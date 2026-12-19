extends Button

const MOEDA_MORTE = preload("res://assets/UI/moeda_morte.png")

@export var cena: PackedScene
@export var icone: Texture2D
# letra das habilidades com 3 ações (com 1 ou 2 vale a do modelo_habilidade da cena)
@export var fonte_resumo_apertada: int = 19
@export var fonte_medo_apertada: int = 40

# o preço de agora: na campanha é o custo do fantasma; no endless ele vem inflado (endless.custo_carta)
# e cresce a cada compra
var custo: int = 0
var custo_base: int = 0
var comprados: int = 0
# quantas vezes ainda dá pra comprar (começa no "usos" do fantasma; no endless não tem limite)
var restantes: int = 0
# a renda que a carta mostra (só no endless; -1 = ainda não mostrou)
var renda_mostrada: int = -1
var tween_renda: Tween
const SEM_LIMITE = 999999
# o tamanho da letra e o espaço do custo na cena, e a largura do número mostrado (a moeda anda junto)
var fonte_custo: int = 0
var area_custo: Vector2
var largura_custo: float = 0.0
var comodo_spawn: String = ""
var comodos_proibidos: Array[String] = []
var pontos_spawn: StringName = &""
var fora_de_casa: bool = false
var sanidade_possuir: float = 0.0
# metade da largura do desenho do fantasma (Fantasma.medir_largura): o corpo não pode cair em cima da parede
var meia_largura: float = 0.0
# só libera na loja com esse tanto de infartos (GameManager.mortes)
var mortes_para_liberar: int = 0
var estava_travada: bool = false
var tipo: int = 0
var tier: int = 1
# Fantasma.paga_com_morte: custa moedas de morte em vez de susto (a moeda do custo troca sozinha)
var paga_morte: bool = false
# o desenho do fantasma, pros pontos fixos mostrarem onde ele vai ficar
var silhueta: Texture2D
var silhueta_escala: Vector2
var silhueta_posicao: Vector2
var silhueta_offset: Vector2
# o que segue o mouse enquanto arrasta; a área do jogo deixa avermelhado onde não pode soltar
var preview: Control
var tween_liberou: Tween
# movimento no baralho (baralho.gd faz a mola com isso): velocidades, fase do balanço,
# tremida do "não", atraso da entrada e onde a arte fica parada
var vel: Vector2 = Vector2.ZERO
var vel_giro: float = 0.0
var vel_escala: float = 0.0
var fase: float = randf() * TAU
var tremida: float = 0.0
var espera: float = 0.0
var arte_base: Vector2
# dava pra comprar no quadro passado (null antes do primeiro)
var podia = null
# a animação do fantasma que roda na arte com o mouse em cima (baralho e montagem do time), e há quanto tempo
var quadros: Array[Texture2D] = []
var duracoes: Array[float] = []
var tempo_animacao: float = 0.0
# a moeda do lado do custo: onde ela fica parada, a escala do editor e o pulo de quando o mouse chega (1 a 0)
var icone_base: Vector2
var icone_escala: Vector2
var pulo_icone: float = 0.0
# linhas de habilidade com cadeado, pela chave da habilidade (Fantasma.chave_de)
var trancadas: Dictionary = {}

func _ready() -> void:
	var fantasma: Fantasma = cena.instantiate()
	custo_base = fantasma.custo
	custo = custo_agora()
	restantes = SEM_LIMITE if no_endless() else fantasma.usos
	comodo_spawn = fantasma.comodo_spawn
	comodos_proibidos = fantasma.comodos_proibidos
	pontos_spawn = fantasma.pontos_spawn
	fora_de_casa = fantasma.fora_de_casa
	sanidade_possuir = fantasma.sanidade_possuir
	meia_largura = fantasma.medir_largura()
	mortes_para_liberar = fantasma.mortes_para_liberar
	tipo = fantasma.tipo
	tier = fantasma.tier
	paga_morte = fantasma.paga_com_morte
	if paga_morte:
		$icone_custo.texture = MOEDA_MORTE
	# o fundo da raridade: um nó por tier, cada um com o seu shader
	for i in range(1, 4):
		get_node("fundo_tier%d" % i).visible = i == tier
	var sprite: AnimatedSprite2D = fantasma.get_node("AnimatedSprite2D")
	silhueta = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	silhueta_escala = sprite.scale * fantasma.scale
	silhueta_posicao = sprite.position * fantasma.scale
	silhueta_offset = sprite.offset
	montar_animacao(sprite.sprite_frames, sprite.animation)

	# o que cada texto pode ocupar, antes de mexer na fonte
	var area_nome = $nome.size
	area_custo = $custo.size
	fonte_custo = $custo.get_theme_font_size("font_size")
	var area_requisito = $rodape2.size

	$arte.texture = icone
	# uma palavra por linha ("Geleia / Roxa")
	$nome.text = fantasma.name.replace(" ", "\n")
	caber($nome, area_nome, 32)
	# a etiqueta do tipo no canto de cima (o nome fica embaixo)
	$etiqueta.mostrar(tipo)
	# nome de duas linhas: a arte desce pra não bater nele
	$arte.offset_top = maxf($arte.offset_top, $nome.position.y + $nome.get_minimum_size().y)
	# a moeda fica onde está no editor, que é do lado do "0" da cena; o número é alinhado
	# à direita, então com 2 dígitos ele anda pra esquerda o tanto que o número cresceu
	var largura_zero = $custo.get_minimum_size().x
	$custo.text = GameManager.numero(custo)
	caber($custo, area_custo, 40)
	largura_custo = $custo.get_minimum_size().x
	var icone_custo: Control = $icone_custo
	icone_custo.position.x -= largura_custo - largura_zero
	# pivô no pé pra balançar e esticar, compensando pro desenho não sair do lugar
	var pivo = Vector2(icone_custo.size.x / 2.0, icone_custo.size.y)
	icone_escala = icone_custo.scale
	icone_custo.position += (icone_custo.pivot_offset - pivo) * (Vector2.ONE - icone_escala)
	icone_custo.pivot_offset = pivo
	icone_base = icone_custo.position
	atualizar_restantes()
	atualizar_renda()
	# seção de requisitos embaixo; sem requisito ela não aparece
	var texto = requisito()
	$rodape1.visible = texto != ""
	$rodape2.visible = texto != ""
	$rodape2.text = "- %s." % texto
	caber($rodape2, area_requisito, 18)

	# uma linha por ação; com 3 cabem só com letras menores
	var acoes = fantasma.acoes
	var altura = 142.0 / maxi(acoes.size(), 2)
	for acao in acoes:
		criar_habilidade(acao, fantasma, altura, acoes.size() > 2)
	fantasma.free()

	# carta travada: escura, com o cadeado e o que falta pra liberar
	$trava/texto.text = "Libera com %d %s" % [mortes_para_liberar, "morte" if mortes_para_liberar == 1 else "mortes"]
	# logo abaixo do nome, que a trava escurece mas não esconde
	$trava/texto.position.y = $nome.position.y + $nome.get_minimum_size().y
	estava_travada = travada()
	$trava.visible = estava_travada
	arte_base = $arte.position

# a parada do fantasma, ou a mais longa se a parada for um quadro só (cavaleiro).
# todos os quadros saem recortados no mesmo retângulo (o que algum deles usa), senão o fantasma muda de tamanho
func montar_animacao(frames: SpriteFrames, anim: StringName) -> void:
	if frames.get_frame_count(anim) < 2:
		for nome in frames.get_animation_names():
			if frames.get_frame_count(nome) > frames.get_frame_count(anim):
				anim = nome
	var imagens = {}
	var usado = Rect2i()
	for i in frames.get_frame_count(anim):
		var textura = frames.get_frame_texture(anim, i)
		var atlas = textura.atlas if textura is AtlasTexture else textura
		if not imagens.has(atlas):
			imagens[atlas] = atlas.get_image()
		# sem imagem (headless não lê a textura de volta) fica o quadro inteiro
		if imagens[atlas] == null or imagens[atlas].is_empty():
			continue
		var regiao = Rect2i(textura.region) if textura is AtlasTexture else Rect2i(Vector2i.ZERO, atlas.get_size())
		var rect = imagens[atlas].get_region(regiao).get_used_rect()
		usado = rect if not usado.has_area() else usado.merge(rect)
	for i in frames.get_frame_count(anim):
		var textura = frames.get_frame_texture(anim, i)
		var recorte = AtlasTexture.new()
		recorte.atlas = textura.atlas if textura is AtlasTexture else textura
		var regiao = textura.region if textura is AtlasTexture else Rect2(Vector2.ZERO, textura.get_size())
		recorte.region = Rect2(regiao.position + Vector2(usado.position), usado.size) if usado.has_area() else regiao
		quadros.append(recorte)
		duracoes.append(frames.get_frame_duration(anim, i) / frames.get_animation_speed(anim))
	if frames.get_animation_loop_mode(anim) == SpriteFrames.LOOP_PINGPONG:
		# Volta pelos quadros intermediários, sem repetir os das extremidades.
		for i in range(quadros.size() - 2, 0, -1):
			quadros.append(quadros[i])
			duracoes.append(duracoes[i])

# o quadro da animação depois de t segundos, em loop
func quadro(t: float) -> Texture2D:
	var total = 0.0
	for d in duracoes:
		total += d
	if total <= 0.0:
		return icone
	t = fmod(t, total)
	for i in quadros.size():
		if t < duracoes[i]:
			return quadros[i]
		t -= duracoes[i]
	return quadros[-1]

# diminui a fonte até o texto caber na área
func caber(label: Label, area: Vector2, minimo: int) -> void:
	var tamanho = label.get_theme_font_size("font_size")
	while tamanho > minimo:
		var preciso = label.get_minimum_size()
		if preciso.x <= area.x and preciso.y <= area.y:
			break
		tamanho -= 2
		label.add_theme_font_size_override("font_size", tamanho)

# onde o fantasma pode ser colocado, ou vazio se pode em qualquer lugar
func requisito() -> String:
	if sanidade_possuir > 0.0:
		return "Só pode ser colocado em quem tem menos de %d de sanidade" % roundi(sanidade_possuir)
	if comodo_spawn != "":
		return "Só pode ser colocado " + no_comodo(comodo_spawn)
	if fora_de_casa:
		return "Só pode ser colocado do lado de fora"
	if pontos_spawn != &"":
		return "Só pode ser colocado " + {&"lareira": "na lareira", &"armadura": "nas armaduras", &"caveira": "num ponto marcado de cada cômodo"}.get(pontos_spawn, "em " + pontos_spawn)
	if not comodos_proibidos.is_empty():
		return "Não pode ser colocado " + ", ".join(comodos_proibidos.map(no_comodo))
	return ""

func no_comodo(comodo: String) -> String:
	return ("na " if comodo == "cozinha" else "no ") + comodo

# resumo da ação à esquerda, medo à direita: cópia do modelo_habilidade da cena
func criar_habilidade(acao: Acao, fantasma: Fantasma, altura: float, apertada: bool) -> void:
	var linha: HBoxContainer = $modelo_habilidade.duplicate()
	linha.name = "habilidade"
	linha.custom_minimum_size.y = altura
	linha.show()
	var resumo: Label = linha.get_node("resumo")
	var medo: Label = linha.get_node("medo")
	resumo.text = acao.resumo
	medo.text = acao.texto_medo(fantasma)
	if apertada:
		resumo.add_theme_font_size_override("font_size", fonte_resumo_apertada)
		medo.add_theme_font_size_override("font_size", fonte_medo_apertada)

	# trancada: cadeado na frente e a linha apagada (libera no menu de ações, com sustos)
	if acao.preco > 0:
		resumo.modulate.a = 0.55
		medo.modulate.a = 0.55
		trancadas[Fantasma.chave_de(cena.resource_path, acao)] = linha
	else:
		linha.get_node("cadeado").free()

	# nome legível: o endless duplica a carta, e nome automático (@HBoxContainer@...) não duplica
	$habilidades.add_child(linha, true)

# a linha perde o cadeado e volta a cor (liberou na fase, ou a carta da conversa no hub)
func destrancar(linha: Control) -> void:
	linha.get_node("cadeado").hide()
	linha.get_node("resumo").modulate.a = 1.0
	linha.get_node("medo").modulate.a = 1.0

# no endless tudo já vem liberado: o jogador escolhe o time antes de ter qualquer morte
func travada() -> bool:
	return not GameManager.endless and GameManager.mortes < mortes_para_liberar

func _process(_delta: float) -> void:
	# liberou num fantasma desta fase: a linha perde o cadeado (os próximos já vêm com ela)
	for chave in trancadas.keys():
		if GameManager.house.liberadas.has(chave):
			destrancar(trancadas[chave])
			trancadas.erase(chave)
	var trancada = travada()
	disabled = trancada or saldo() < custo or restantes <= 0
	# sem sustos ou sem usos a carta escurece (a travada já tem o escuro por cima);
	# transparente não, senão aparecem as outras cartas do leque por trás
	modulate = Color(0.45, 0.45, 0.45) if disabled and not trancada else Color.WHITE
	atualizar_renda()
	# a etiqueta sai pra fora da carta, onde o escuro da trava não chega: fica por cima dele e escurece sozinha
	var escuro = 1.0 - $trava/escuro.modulate.a
	$etiqueta.modulate = Color(escuro, escuro, escuro) if trancada else Color.WHITE
	if trancada != estava_travada:
		$trava.visible = trancada
		if not trancada:
			liberou()
		estava_travada = trancada
	# deu pra comprar agora: pula no leque e pisca
	if not disabled and podia == false:
		vel.y -= 420.0
		vel_escala += 0.3
		piscar()
	podia = not disabled

# a moeda com o mouse em cima: flutua devagar, balança e estica de leve; sem dinheiro,
# treme um pouquinho; ao chegar o mouse, dá um pulinho. tudo a partir da posição e da escala do editor
func animar_icone(dt: float, em_cima: bool) -> void:
	var icone_custo: Control = $icone_custo
	pulo_icone = move_toward(pulo_icone, 0.0, dt * 3.0)
	if not em_cima:
		var volta = minf(dt * 12.0, 1.0)
		icone_custo.position = icone_custo.position.lerp(icone_base, volta)
		icone_custo.rotation = lerpf(icone_custo.rotation, 0.0, volta)
		icone_custo.scale = icone_custo.scale.lerp(icone_escala, volta)
		return
	var t = tempo_animacao
	var pop = 1.0 + 0.25 * pulo_icone * cos((1.0 - pulo_icone) * 14.0)
	if disabled:
		icone_custo.position = icone_base + Vector2(sin(t * 50.0) * 0.6, 0.0)
		icone_custo.rotation = sin(t * 37.0) * 0.03
		icone_custo.scale = icone_escala * pop
	else:
		var altura = 0.5 - 0.5 * cos(t * 3.0)
		icone_custo.position = icone_base + Vector2(0.0, -altura * 3.0)
		icone_custo.rotation = sin(t * 2.0) * 0.07
		icone_custo.scale = icone_escala * Vector2(1.0 - altura * 0.05, 1.0 + altura * 0.05) * pop

func preparar_brilho() -> void:
	if $brilho.material == null:
		$brilho.material = CanvasItemMaterial.new()
		$brilho.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	$brilho.show()

# uma piscada clara na cor do tipo (ficou comprável, comprou)
func piscar() -> void:
	preparar_brilho()
	$brilho.modulate = Color(Fantasma.COR_TIPO[tipo].lightened(0.5), 0.8)
	var tween = create_tween().set_ignore_time_scale()
	tween.tween_property($brilho, "modulate:a", 0.0, 0.35)
	tween.tween_callback($brilho.hide)

# chegou nas mortes que faltavam: a carta brilha e a arte e o custo dão um pulinho
func liberou() -> void:
	GameManager.som.tocar_ui("carta_liberada")
	if tween_liberou:
		tween_liberou.kill()
	preparar_brilho()
	$brilho.modulate = Color(1, 1, 1, 0)
	tween_liberou = create_tween().set_parallel().set_ignore_time_scale()
	for no in [$arte, $custo]:
		no.pivot_offset = no.size / 2.0
		no.scale = Vector2.ONE * 1.35
		tween_liberou.tween_property(no, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# duas piscadas
	var pisca = create_tween().set_ignore_time_scale()
	for i in 2:
		pisca.tween_property($brilho, "modulate:a", 0.8, 0.1)
		pisca.tween_property($brilho, "modulate:a", 0.0, 0.35)
	pisca.tween_callback($brilho.hide)

func saldo() -> int:
	return GameManager.moedas_morte if paga_morte else GameManager.sustos

# o nó do endless da casa, ou null na campanha (e no hub, onde a casa já foi embora)
func no_endless() -> Node:
	if not GameManager.endless or not is_instance_valid(GameManager.house):
		return null
	return GameManager.house.get_node_or_null("endless")

func custo_agora() -> int:
	var endless = no_endless()
	return endless.custo_carta(custo_base, comprados) if endless else custo_base

# o número do custo, com a moeda do lado andando o tanto que ele mudou de largura.
# inflou (endless, depois de comprar): o preço novo pula e fica vermelho um instante
func mostrar_custo(inflou: bool = false) -> void:
	$custo.add_theme_font_size_override("font_size", fonte_custo)
	$custo.text = GameManager.numero(custo)
	caber($custo, area_custo, 40)
	var largura = $custo.get_minimum_size().x
	icone_base.x -= largura - largura_custo
	largura_custo = largura
	if not inflou:
		return
	var custo_label: Label = $custo
	var escuro = custo_label.get_theme_color("font_color")
	custo_label.pivot_offset = custo_label.size / 2.0
	custo_label.scale = Vector2.ONE * 1.6
	var tween = create_tween().set_ignore_time_scale()
	tween.tween_property(custo_label, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(func(k): custo_label.add_theme_color_override("font_color", Color(0.75, 0.1, 0.08).lerp(escuro, k)), 0.0, 1.0, 0.8)
	pulo_icone = 1.0

func comprou() -> void:
	var pago = custo
	if paga_morte:
		GameManager.moedas_morte -= pago
	else:
		GameManager.sustos -= pago
	# as moedas saem do saldo e voam até onde a carta caiu
	GameManager.house.ui.gastar_moedas(paga_morte, pago, get_viewport().get_mouse_position())
	restantes -= 1
	comprados += 1
	# no endless o próximo sai mais caro: o gasto pula do chão e o preço da carta incha
	if no_endless():
		Onomatopeia.soltar("-" + GameManager.numero(pago), GameManager.house.get_global_mouse_position() + Vector2(0, -70), Color(1, 0.4, 0.35), 3.5)
		custo = custo_agora()
		mostrar_custo(true)
	atualizar_restantes()
	# volta pra mão com um tranco e pisca
	vel_escala += 1.2
	vel_giro += randf_range(-2.0, 2.0)
	piscar()

# no endless cada fantasma na casa rende moedas sozinho: a carta mostra quanto, e o número cresce
# junto com o multiplicador (pulando, pra ver que subiu)
func atualizar_renda() -> void:
	var endless = no_endless()
	if endless == null:
		$renda.hide()
		return
	var valor = endless.renda_de(tier)
	if valor == renda_mostrada:
		return
	var subiu = renda_mostrada >= 0 and valor > renda_mostrada
	renda_mostrada = valor
	$renda.text = "renda +%s a cada %ds" % [GameManager.numero(valor), roundi(endless.intervalo_renda)]
	$renda.show()
	if subiu:
		if tween_renda:
			tween_renda.kill()
		$renda.scale = Vector2(1.35, 1.35)
		tween_renda = create_tween().set_ignore_time_scale()
		tween_renda.tween_property($renda, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func atualizar_restantes() -> void:
	if restantes >= SEM_LIMITE - comprados:
		$restam.text = "sem limite" if comprados == 0 else "comprou %d" % comprados
	else:
		$restam.text = "%s %d" % ["resta" if restantes == 1 else "restam", restantes]

func _get_drag_data(_at_position: Vector2) -> Variant:
	if disabled:
		chacoalhar()
		# faltou moeda: o saldo dela treme junto
		if not travada() and restantes > 0:
			GameManager.house.ui.sem_moedas(paga_morte)
		return null

	# tamanho fixo, senão ícone recortado de sprite grande vem enorme;
	# o preview fica com o canto no mouse, então centraliza dentro de um Control
	var imagem = TextureRect.new()
	imagem.texture = icone
	imagem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	imagem.size = Vector2(72, 72)
	imagem.position = -imagem.size / 2
	preview = Control.new()
	preview.add_child(imagem)
	set_drag_preview(preview)
	GameManager.som.tocar_ui("carta_pegar")
	return self

# chacoalha quando tenta arrastar sem poder comprar (o baralho faz o balanço)
func chacoalhar() -> void:
	tremida = 1.0
