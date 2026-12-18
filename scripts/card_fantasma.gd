extends Button

const MOEDA_MORTE = preload("res://assets/UI/moeda_morte.png")

@export var cena: PackedScene
@export var icone: Texture2D
# letra das habilidades com 3 ações (com 1 ou 2 vale a do modelo_habilidade da cena)
@export var fonte_resumo_apertada: int = 19
@export var fonte_medo_apertada: int = 40

var custo: int = 0
# quantas vezes ainda dá pra comprar (começa no "usos" do fantasma)
var restantes: int = 0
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
# os de tier 3 custam moedas de morte; os outros, de susto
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
	custo = fantasma.custo
	restantes = fantasma.usos
	comodo_spawn = fantasma.comodo_spawn
	comodos_proibidos = fantasma.comodos_proibidos
	pontos_spawn = fantasma.pontos_spawn
	fora_de_casa = fantasma.fora_de_casa
	sanidade_possuir = fantasma.sanidade_possuir
	meia_largura = fantasma.medir_largura()
	mortes_para_liberar = fantasma.mortes_para_liberar
	tipo = fantasma.tipo
	tier = fantasma.tier
	paga_morte = tier >= 3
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
	var area_custo = $custo.size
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
	$custo.text = str(custo)
	caber($custo, area_custo, 40)
	var icone_custo: Control = $icone_custo
	icone_custo.position.x -= $custo.get_minimum_size().x - largura_zero
	# pivô no pé pra balançar e esticar, compensando pro desenho não sair do lugar
	var pivo = Vector2(icone_custo.size.x / 2.0, icone_custo.size.y)
	icone_escala = icone_custo.scale
	icone_custo.position += (icone_custo.pivot_offset - pivo) * (Vector2.ONE - icone_escala)
	icone_custo.pivot_offset = pivo
	icone_base = icone_custo.position
	atualizar_restantes()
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

# a parada do fantasma, ou a mais longa se a parada for um quadro só (geleia, cavaleiro, palhaço).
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
		return "Só pode ser colocado " + {&"lareira": "na lareira", &"armadura": "nas armaduras"}.get(pontos_spawn, "em " + pontos_spawn)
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

func comprou() -> void:
	if paga_morte:
		GameManager.moedas_morte -= custo
	else:
		GameManager.sustos -= custo
	# as moedas saem do saldo e voam até onde a carta caiu
	GameManager.house.ui.gastar_moedas(paga_morte, custo, get_viewport().get_mouse_position())
	restantes -= 1
	atualizar_restantes()
	# volta pra mão com um tranco e pisca
	vel_escala += 1.2
	vel_giro += randf_range(-2.0, 2.0)
	piscar()

func atualizar_restantes() -> void:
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
