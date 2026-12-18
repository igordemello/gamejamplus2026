extends Node2D
class_name Fantasma

const CONTORNO = preload("res://assets/contorno.tres")
const FUMACA = preload("res://scene/fumaca.tscn")
const EFEITO_GRUPO = preload("res://scripts/efeito_grupo.gd")
const ICONE_MOVER = preload("res://assets/UI/mover.png")
# susto em área: cada pessoa a mais soma isso ao medo de todas, até o máximo
const BONUS_POR_PESSOA = 0.25
const BONUS_MAXIMO = 2.0
# da mais fraca (2 pessoas) pra mais forte (5 ou mais)
const CORES_GRUPO = [Color(1, 0.85, 0.3), Color(1, 0.55, 0.15), Color(1, 0.25, 0.2), Color(1, 0.2, 0.7)]

enum Tipo {
	Aparicao,
	Poltergeist,
	Espectro,
	Demonio
}

const NOME_TIPO = {
	Tipo.Aparicao: "Aparição",
	Tipo.Poltergeist: "Poltergeist",
	Tipo.Espectro: "Espectro",
	Tipo.Demonio: "Demônio"
}

# cor da faixa do tipo na carta (a única cor da interface fora o preto, o branco e o papel)
const COR_TIPO = {
	Tipo.Aparicao: Color(0.27, 0.45, 0.55),
	Tipo.Poltergeist: Color(0.45, 0.28, 0.55),
	Tipo.Espectro: Color(0.27, 0.47, 0.3),
	Tipo.Demonio: Color(0.6, 0.18, 0.15)
}

# quanto da sanidade do npc cada susto tira, em relação ao medo da ação: tier baixo quebra o escudo, tier alto assusta
const SANIDADE_POR_TIER = {1: 0.6, 2: 0.35, 3: 0.15}

# tabela de eficácia: pra cada fraqueza de npc, os outros três tipos na ordem eficaz, neutro, não eficaz
const CONTRA = {
	Tipo.Demonio: [Tipo.Poltergeist, Tipo.Aparicao, Tipo.Espectro],
	Tipo.Poltergeist: [Tipo.Demonio, Tipo.Espectro, Tipo.Aparicao],
	Tipo.Aparicao: [Tipo.Espectro, Tipo.Demonio, Tipo.Poltergeist],
	Tipo.Espectro: [Tipo.Aparicao, Tipo.Poltergeist, Tipo.Demonio],
}

@export var custo: int = 5
# a carta cobra em moedas de morte em vez de moedas de susto (hoje nenhum fantasma: até os de tier 3 custam susto)
@export var paga_com_morte: bool = false
# raridade: o jogo só tem tier 1 a 3 (a carta tem um fundo pra cada)
@export_range(1, 3) var tier: int = 1
@export var tipo: Tipo = Tipo.Aparicao
# quantas vezes dá pra comprar esse fantasma na loja
@export var usos: int = 5

# nome do nó do cômodo (level/comodos) onde pode ser colocado, vazio = qualquer lugar
@export var comodo_spawn: String = ""
@export var comodos_proibidos: Array[String] = []
# se preenchido, só pode ser colocado num ponto livre desse grupo (ex.: "armadura")
@export var pontos_spawn: StringName = &""
# só pode ser colocado do lado de fora da casa, na grama
@export var fora_de_casa: bool = false
# > 0: só pode ser colocado em cima de um convidado com a sanidade abaixo disso, que vira o corpo dele
@export var sanidade_possuir: float = 0.0
# o convidado em cima de quem ele foi colocado (a area_jogo preenche antes da invocação)
var possuido: Npc

@export var acoes: Array[Acao] = []
@export var raio_clique: float = 32.0
# só aparece na loja depois dessa quantidade de infartos (GameManager.mortes)
@export var mortes_para_liberar: int = 0
# ganha a ação "Mover": some e aparece onde o jogador escolher, respeitando as regras de onde pode ser colocado.
# quem não alcança o próprio alvo sozinho precisa disso, senão fica dependendo de quem passa por perto
@export var pode_mover: bool = false
@export var recarga_mover: float = 30.0
# ganha a ação "Mover": some e aparece num ponto livre desse grupo (Marker2D com ponto_spawn.gd; a caveira
# tem um por cômodo, grupo "caveira"). é o ponto fixo do cavaleiro com o Mover do diabrete
@export var pontos_teleporte: StringName = &""
@export var recarga_teleporte: float = 45.0
# sem ação pra fazer, anda devagar por perto em vez de ficar parado
@export var passeia: bool = false
@export var velocidade_passeio: float = 45.0
@export var raio_passeio: float = 200.0
# passeia pela casa toda em vez de ficar no próprio cômodo (nunca em cômodo proibido)
@export var passeio_casa: bool = false
@export var espera_passeio_min: float = 2.0
@export var espera_passeio_max: float = 5.0

var recarga_restante: Dictionary = {}
var selecionado: bool = false
# cópia por fantasma, senão o brilho de um acende todos
var material_fantasma: ShaderMaterial = CONTORNO.duplicate()
var escala_sprite: Vector2 = Vector2.ZERO
var tween_pulinho: Tween
var tween_negar: Tween
var tween_aparecer: Tween
# escala do nó como veio da cena; com o mouse em cima ele cresce um pouco a partir dela
var escala_raiz: Vector2 = Vector2.ZERO
# brilho de ectoplasma em volta, pulsando devagar (no escuro é por ele que se acha o fantasma)
var luz: PointLight2D
var tempo_luz: float = randf() * TAU
# O bônus da piada é individual e uma nova aplicação renova o efeito.
var multiplicador_susto: float = 1.0
var tempo_buff_piada: float = 0.0
var tween_buff_piada: Tween
var rotulo_buff_piada: Label
# o mouse está em cima (decidido no _process): depois de entrar, o raio fica maior pra sair
var no_hover: bool = false
# o mouse está no ícone dele na lista de fantasmas
var destacado: bool = false
# criadas ao entrar na casa, não na cena: assim não aparecem na carta, que lista as ações próprias dele
var acao_mover: Acao
var acao_teleporte: Acao
# sumindo pra reaparecer em outro lugar com Mover: conta como ocupado
var sumindo: bool = false
var destino_passeio: Vector2 = Vector2.INF
var espera_passeio: float = randf_range(1.0, 3.0)
var tempo_passeio: float = 0.0
# caminho da navegação até o destino de andar_pelo_caminho
var caminho: PackedVector2Array = PackedVector2Array()
var indice_caminho: int = 0
var destino_caminho: Vector2 = Vector2.INF
var quadro_caminho: int = 0
# preso pelo policial: parado, cinza e sem ações até zerar (quem conta é a marca_atracao)
var tempo_preso: float = 0.0
# > 0: um inimigo vem vindo, não passeia
var esperando: float = 0.0
# metade da largura do desenho (medir_largura): até onde o corpo vai pros lados
var meia_largura: float = -1.0

func _enter_tree() -> void:
	add_to_group("fantasma")
	if meia_largura < 0.0:
		meia_largura = medir_largura()
	if pode_mover and acao_mover == null:
		acao_mover = Acao.new()
		acao_mover.nome = "Mover"
		acao_mover.descricao = "Some e reaparece onde você mirar."
		acao_mover.recarga = recarga_mover
		acao_mover.metodo = &"mover_para"
		acao_mover.mira = true
		acao_mover.icone = ICONE_MOVER
		acoes = acoes.duplicate()
		acoes.append(acao_mover)
	if pontos_teleporte != &"" and acao_teleporte == null:
		acao_teleporte = Acao.new()
		acao_teleporte.nome = "Mover"
		acao_teleporte.descricao = "Some numa labareda e aparece num dos pontos marcados (um em cada cômodo)."
		acao_teleporte.recarga = recarga_teleporte
		acao_teleporte.metodo = &"teleportar"
		acao_teleporte.mira = true
		acao_teleporte.dica_mira = "Clique num ponto livre"
		acao_teleporte.icone = ICONE_MOVER
		acoes = acoes.duplicate()
		acoes.append(acao_teleporte)
	if luz == null:
		var sprite: AnimatedSprite2D = $AnimatedSprite2D
		luz = PointLight2D.new()
		luz.texture = preload("res://assets/luz.tres")
		luz.color = Color(0.55, 1.0, 0.8)
		luz.texture_scale = 0.9
		luz.position = sprite.position + sprite.offset * sprite.scale
		add_child(luz)

func _process(delta: float) -> void:
	# a recarga anda no tempo do jogo: na câmera lenta ela também desacelera
	var real = minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	for acao in recarga_restante:
		var antes = recarga_restante[acao]
		recarga_restante[acao] = maxf(antes - delta, 0.0)
		# piscadinha avisando que a ação ficou pronta de novo
		if antes > 0.0 and recarga_restante[acao] == 0.0:
			piscar(1, 0.08)

	tempo_luz += delta
	luz.energy = 0.55 + 0.15 * sin(tempo_luz * 1.5)

	no_hover = mouse_em_cima()
	esperando = maxf(esperando - delta, 0.0)
	passear(delta)
	var destaque = selecionado or no_hover or destacado
	$AnimatedSprite2D.material = material_fantasma
	material_fantasma.set_shader_parameter("contorno", destaque)
	if not (tween_aparecer and tween_aparecer.is_running()):
		if escala_raiz == Vector2.ZERO:
			escala_raiz = scale
		scale = scale.lerp(escala_raiz * (1.08 if destaque else 1.0), minf(15.0 * real, 1.0))

# onomatopeia em cima do desenho (a luz fica no meio dele)
func onomatopeia(texto: String, cor: Color) -> void:
	Onomatopeia.soltar(texto, global_position + luz.position * scale - Vector2(0, 55), cor)

# fica branco rapidinho algumas vezes
func piscar(vezes: int, duracao: float) -> void:
	var tween = create_tween()
	for i in vezes:
		tween.tween_callback(material_fantasma.set_shader_parameter.bind("brilho", 1.0))
		tween.tween_interval(duracao)
		tween.tween_callback(material_fantasma.set_shader_parameter.bind("brilho", 0.0))
		tween.tween_interval(duracao)

# mede do meio do desenho, porque alguns fantasmas têm a origem nos pés. com ele em destaque o raio
# é maior: o fantasma cresce 8% e o centro do desenho anda, e sem folga o hover ficava piscando na borda
func centro_desenho() -> Vector2:
	var sprite: AnimatedSprite2D = $AnimatedSprite2D
	return sprite.global_position + sprite.offset * sprite.global_scale

func contem_ponto(ponto: Vector2) -> bool:
	return centro_desenho().distance_to(ponto) <= raio_clique * (1.25 if no_hover else 1.0)

func mouse_em_cima() -> bool:
	return contem_ponto(get_global_mouse_position())

# O tween usa tempo de jogo e continua contando mesmo se o fantasma estiver preso.
func receber_buff_piada(multiplicador: float, duracao: float) -> void:
	if tween_buff_piada:
		tween_buff_piada.kill()
	if rotulo_buff_piada == null:
		rotulo_buff_piada = Label.new()
		rotulo_buff_piada.name = "buff_piada"
		rotulo_buff_piada.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotulo_buff_piada.z_index = 3
		rotulo_buff_piada.material = preload("res://assets/sem_luz.tres")
		rotulo_buff_piada.add_theme_font_size_override("font_size", 20)
		rotulo_buff_piada.add_theme_color_override("font_color", Color(0.65, 1.0, 0.72))
		rotulo_buff_piada.add_theme_color_override("font_outline_color", Color(0.06, 0.09, 0.06))
		rotulo_buff_piada.add_theme_constant_override("outline_size", 5)
		add_child(rotulo_buff_piada)
	multiplicador_susto = multiplicador
	rotulo_buff_piada.show()
	atualizar_buff_piada(duracao)
	tween_buff_piada = create_tween()
	tween_buff_piada.tween_method(atualizar_buff_piada, duracao, 0.0, duracao)

func atualizar_buff_piada(restante: float) -> void:
	tempo_buff_piada = restante
	if restante <= 0.0:
		multiplicador_susto = 1.0
		rotulo_buff_piada.hide()
		return
	rotulo_buff_piada.text = "x%s - %ds" % [str(multiplicador_susto), ceili(restante)]
	var sprite: AnimatedSprite2D = $AnimatedSprite2D
	var textura = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	var tam = textura.get_size()
	var retangulo = Rect2(sprite.offset - (tam / 2.0 if sprite.centered else Vector2.ZERO), tam)
	var desenho: Rect2 = sprite.transform * retangulo
	rotulo_buff_piada.size = rotulo_buff_piada.get_minimum_size()
	rotulo_buff_piada.position = Vector2(desenho.get_center().x - rotulo_buff_piada.size.x / 2.0, desenho.position.y - rotulo_buff_piada.size.y - 6.0)

func liberada(acao: Acao) -> bool:
	return acao.preco <= 0 or GameManager.house.liberadas.has(chave_de(scene_file_path, acao))

# a ação liberada vale pra todo fantasma da mesma cena até o fim da fase (a casa guarda; a carta também lê)
static func chave_de(cena: String, acao: Acao) -> String:
	return cena + ":" + acao.metodo

# o preço pra liberar a ação, em moedas de morte: o da ação na campanha; no endless vem inflado e
# cresce a cada habilidade liberada na partida (endless.preco_habilidade)
func preco(acao: Acao) -> int:
	var house = GameManager.house
	if acao.preco > 0 and is_instance_valid(house) and house.endless:
		return house.endless.preco_habilidade(acao.preco)
	return acao.preco

# o menu de ações chama quando a ação encheu (já conferiu as moedas de morte)
func comprar(acao: Acao) -> void:
	var pago = preco(acao)
	GameManager.moedas_morte -= pago
	# as moedas saem do saldo e voam até ele
	GameManager.house.ui.gastar_moedas(true, pago, luz.get_global_transform_with_canvas().origin)
	GameManager.house.liberadas[chave_de(scene_file_path, acao)] = true
	if GameManager.house.endless:
		GameManager.house.endless.liberou_habilidade(pago, global_position + luz.position * scale)
	pulinho()
	onomatopeia("LIBERADO!", Color(0.86, 0.84, 0.76))
	GameManager.house.camera.tremer(6.0)
	GameManager.house.pos.chutar(4.0)

func executar(acao: Acao) -> void:
	if congelado():
		avisar_preso()
	elif not liberada(acao):
		negar()
	elif acao.mira and recarga_restante.get(acao, 0.0) <= 0.0:
		GameManager.house.ui.get_node("area_jogo").comecar_mira(self, acao)
	elif recarga_restante.get(acao, 0.0) <= 0.0 and call(acao.metodo):
		acao_feita(acao)
	else:
		negar()

# escolheu o lugar da ação com mira
func executar_mira(acao: Acao, onde: Vector2) -> void:
	if congelado():
		avisar_preso()
	elif recarga_restante.get(acao, 0.0) <= 0.0 and call(acao.metodo, onde):
		acao_feita(acao)
	else:
		negar()

func acao_feita(acao: Acao) -> void:
	recarga_restante[acao] = acao.recarga
	pulinho()
	# a casa sente: as luzes em volta piscam
	GameManager.house.piscar_luzes(global_position, 0.25)

# onde a ação pega, pra desenhar no chão: {"centro", "raio"}, {"comodo"} ou vazio se não tem área fixa
func area_de(_acao: Acao) -> Dictionary:
	return {}

# o desenho corta na parede (o susto não passa dela); quem atravessa parede põe "atravessa"
func area_raio(raio: float) -> Dictionary:
	return {"centro": global_position, "raio": raio}

# no corredor, que não é cômodo, a área é um círculo
func area_comodo(raio_corredor: float = 250.0) -> Dictionary:
	var comodo = GameManager.house.comodo_em(global_position)
	return area_raio(raio_corredor) if comodo == "" else {"comodo": comodo}

# metade da largura do que está desenhado no 1º quadro, a partir da origem (sem ler a imagem, como
# no headless, fica o quadro inteiro)
func medir_largura() -> float:
	var sprite: AnimatedSprite2D = get_node("AnimatedSprite2D")
	var textura = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	var usado = Rect2(Vector2.ZERO, textura.get_size())
	var imagem = textura.get_image()
	if imagem and not imagem.is_empty():
		usado = Rect2(imagem.get_used_rect())
	var x = Vector2(usado.position.x, usado.end.x) + Vector2.ONE * (sprite.offset.x - (textura.get_width() / 2.0 if sprite.centered else 0.0))
	x = x * sprite.scale.x + Vector2.ONE * sprite.position.x
	return maxf(absf(x.x), absf(x.y)) * absf(scale.x)

# o corpo inteiro cabe em pos: o pé e as beiradas do desenho (meia pra cada lado) no chão da casa,
# ou fora dela pra quem fica lá fora. as paredes do lado ficam por baixo de todo mundo, e sem isso
# o desenho passava por cima delas
static func cabe(pos: Vector2, meia: float, fora: bool) -> bool:
	var house = GameManager.house
	for x in [0.0, -meia, meia]:
		var ponto = pos + Vector2(x, 0.0)
		if (not house.fora_de_casa(ponto)) if fora else house.eh_parede(ponto):
			return false
	return true

func cabe_em(pos: Vector2) -> bool:
	return cabe(pos, meia_largura, fora_de_casa)

# a área de area_comodo: o mesmo cômodo dele; no corredor, perto e sem parede no meio
func no_meu_comodo(pos: Vector2, raio_corredor: float = 250.0) -> bool:
	var comodo = GameManager.house.comodo_em(global_position)
	if comodo != "":
		return GameManager.house.comodo_em(pos) == comodo
	return global_position.distance_to(pos) <= raio_corredor and ve(pos)

# susto não atravessa parede: só pega quem dá pra ver dele (ou do ponto de, se passar)
func ve(pos: Vector2, de: Vector2 = Vector2.INF) -> bool:
	return GameManager.house.linha_livre(global_position if de == Vector2.INF else de, pos)

# quanto o susto em área vale pra cada um quando pega essa quantidade de gente
func bonus_em_grupo(quantos: int) -> float:
	return minf(1.0 + BONUS_POR_PESSOA * maxi(quantos - 1, 0), BONUS_MAXIMO)

func medo_em_grupo(medo: int, quantos: int) -> int:
	return roundi(medo * bonus_em_grupo(quantos))

# pegou mais de um: raios até cada pessoa, impacto proporcional à quantidade e o multiplicador na tela.
# chame antes de assustar (quem infarta ou foge muda de estado no susto)
func sentir_grupo(npcs: Array, centro: Vector2 = Vector2.INF) -> void:
	var quantos = npcs.size()
	if quantos < 2:
		return
	var house = GameManager.house
	if centro == Vector2.INF:
		centro = global_position + luz.position * scale
	var nivel = mini(quantos - 2, CORES_GRUPO.size() - 1)
	var cor = CORES_GRUPO[nivel]
	var efeito = EFEITO_GRUPO.new()
	efeito.centro = centro
	efeito.alvos = npcs
	efeito.cor = cor
	efeito.forca = float(nivel + 1)
	house.y_sort.add_child(efeito)

	# bem acima: logo abaixo fica a onomatopeia da própria ação
	var acima = centro + Vector2(0, -210)
	Onomatopeia.soltar("%d DE UMA VEZ!" % quantos, acima, cor, 4.0 + nivel)
	Onomatopeia.soltar("MEDO X%s" % str(snappedf(bonus_em_grupo(quantos), 0.01)), acima + Vector2(0, 42.0 + 6.0 * nivel), Color.WHITE, 3.0 + 0.5 * nivel)

	GameManager.hitstop(0.06 + 0.035 * nivel)
	house.camera.tremer(5.0 + 3.0 * nivel)
	house.camera.chutar(0.03 + 0.02 * nivel)
	house.pos.chutar(3.0 + nivel)
	house.piscar_luzes(centro, 0.3 + 0.1 * nivel)
	# o mesmo sininho, mais agudo quanto mais gente
	var som = GameManager.som.tocar("carta_liberada")
	if som:
		som.pitch_scale = 1.0 + 0.18 * nivel

# ação com mira: dá pra escolher esse lugar? mover vale pela mesma regra de colocar a carta;
# teleportar, só perto de um ponto livre do grupo dele
func mira_valida(acao: Acao, onde: Vector2) -> bool:
	var area_jogo = GameManager.house.ui.get_node("area_jogo")
	if acao == acao_teleporte and acao != null:
		return area_jogo.ponto_livre_perto(pontos_teleporte, onde) != null
	return acao == acao_mover and area_jogo.pode_soltar_em(self, onde)

# some numa fumaça e aparece lá; o caminho é na hora, então não vale no meio de outra ação
func mover_para(onde: Vector2) -> bool:
	if ocupado_agora():
		return false
	sumir_e_aparecer(onde, "VUUSH!", Color(0.7, 1, 0.9))
	return true

# some numa labareda e aparece no ponto livre mais perto de onde clicou. o ponto de onde saiu
# (o da invocação ou o do último teleporte) fica livre, e o novo fica com ele
func teleportar(onde: Vector2) -> bool:
	if ocupado_agora():
		return false
	var ponto = GameManager.house.ui.get_node("area_jogo").ponto_livre_perto(pontos_teleporte, onde)
	if ponto == null:
		return false
	for grupo in [pontos_spawn, pontos_teleporte]:
		if grupo == &"":
			continue
		for outro in get_tree().get_nodes_in_group(grupo):
			if outro.get("ocupante") == self:
				outro.ocupante = null
	ponto.ocupante = self
	piscar(1, 0.06)
	sumir_e_aparecer(ponto.global_position, "FWOOSH!", Color(0.85, 0.5, 1))
	GameManager.house.pos.chutar(3.0)
	return true

# encolhe e some numa fumaça, e aparece lá com o pulinho do aparecer()
func sumir_e_aparecer(onde: Vector2, texto: String, cor: Color) -> void:
	destino_passeio = Vector2.INF
	caminho = PackedVector2Array()
	sumindo = true
	onomatopeia(texto, cor)
	GameManager.som.tocar("vush")
	var fumaca = FUMACA.instantiate()
	fumaca.position = get_parent().to_local(global_position)
	get_parent().add_child(fumaca)
	var some = create_tween()
	some.tween_property(self, "scale", escala_raiz * 0.2 if escala_raiz != Vector2.ZERO else scale * 0.2, 0.12)
	some.parallel().tween_property(self, "modulate:a", 0.0, 0.12)
	some.tween_callback(func():
		global_position = onde
		sumindo = false
		aparecer())

# chamado quando é solto da loja: cresce com um pulinho e aparece
func aparecer() -> void:
	if escala_raiz == Vector2.ZERO:
		escala_raiz = scale
	scale = escala_raiz * 0.3
	modulate.a = 0.0
	tween_aparecer = create_tween().set_parallel()
	tween_aparecer.tween_property(self, "scale", escala_raiz, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween_aparecer.tween_property(self, "modulate:a", 1.0, 0.15)
	# fumaça no chão e uma tremidinha
	var fumaca = FUMACA.instantiate()
	fumaca.position = get_parent().to_local(global_position)
	get_parent().add_child(fumaca)
	GameManager.house.camera.tremer(3.0)

func preso() -> bool:
	return tempo_preso > 0.0

# preso ou sendo sugado: não age
func congelado() -> bool:
	return not is_processing()

func prender(tempo: float) -> void:
	tempo_preso = tempo
	congelar(true)

func libertar() -> void:
	tempo_preso = 0.0
	congelar(false)
	piscar(2, 0.06)

func avisar_preso() -> void:
	negar()
	onomatopeia("PRESO!", Color(0.75, 0.77, 0.85))

# parado de tudo (preso, ou sendo sugado pelo cientista): sem _process, então nem anda, nem recarrega, nem acende
func congelar(sim: bool) -> void:
	set_process(not sim)
	set_physics_process(not sim)
	destino_passeio = Vector2.INF
	material_fantasma.set_shader_parameter("contorno", false)
	if escala_raiz != Vector2.ZERO:
		scale = escala_raiz
	luz.energy = 0.15 if sim else 0.55
	var tween = create_tween()
	tween.tween_method(func(x): material_fantasma.set_shader_parameter("cinza", x), 0.0 if sim else 1.0, 1.0 if sim else 0.0, 0.3)

# amassa e estica rapidinho quando usa uma ação
func pulinho() -> void:
	var sprite: AnimatedSprite2D = $AnimatedSprite2D
	if escala_sprite == Vector2.ZERO:
		escala_sprite = sprite.scale
	if tween_pulinho:
		tween_pulinho.kill()
	tween_pulinho = create_tween()
	tween_pulinho.tween_property(sprite, "scale", escala_sprite * Vector2(1.25, 0.8), 0.06)
	tween_pulinho.tween_property(sprite, "scale", escala_sprite, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# balança a cabeça que não quando a ação não deu (recarregando ou ninguém perto)
func negar() -> void:
	var sprite: AnimatedSprite2D = $AnimatedSprite2D
	# o offset é em pixels da arte; assim dá uns 5 px na tela em qualquer escala
	var passo = 5.0 / sprite.global_scale.x
	if tween_negar:
		tween_negar.kill()
	tween_negar = create_tween()
	for x in [passo, -passo, passo * 0.5, 0.0]:
		tween_negar.tween_property(sprite, "offset:x", x, 0.05)

# parado por um tempo, depois anda até um ponto ali perto, no mesmo cômodo. para com o mouse em cima
# (pra dar pra clicar) e quando tem o que fazer
func passear(delta: float) -> void:
	if not passeia:
		return
	if selecionado or no_hover or ocupado_agora() or esperando > 0.0:
		destino_passeio = Vector2.INF
		return
	if destino_passeio == Vector2.INF:
		espera_passeio -= delta
		if espera_passeio <= 0.0:
			espera_passeio = randf_range(espera_passeio_min, espera_passeio_max)
			destino_passeio = sortear_passeio()
			tempo_passeio = 0.0
		return
	tempo_passeio += delta
	var antes = global_position
	mover_passeio(destino_passeio, velocidade_passeio * delta)
	if global_position != antes:
		virar_para(antes.direction_to(global_position))
	if global_position.distance_to(destino_passeio) <= 4.0 or tempo_passeio > 8.0:
		destino_passeio = Vector2.INF

# ficou tempo demais em cima de alguém: quem passeia vai pra outro lugar; parado por natureza, não muda
func redirecionar() -> bool:
	if not passeia or ocupado_agora():
		return false
	destino_passeio = sortear_passeio()
	tempo_passeio = 0.0
	return destino_passeio != Vector2.INF

# um inimigo está vindo pegar ele: fica parado até ele chegar (o inimigo chama todo quadro)
func esperar_inimigo() -> void:
	esperando = 0.2

func ocupado_agora() -> bool:
	return sumindo or (has_method("ocupado") and call("ocupado")) or (has_method("ocupada") and call("ocupada"))

# um ponto da malha ali perto, no mesmo cômodo, sem parede nem cômodo proibido. INF se não achar
func sortear_passeio() -> Vector2:
	var house = GameManager.house
	var comodo = house.comodo_em(global_position)
	# caiu num cômodo proibido (empurrado ou de um caminho antigo): o passeio é o jeito de sair de lá
	var saindo = house.comodo_proibido(global_position, comodos_proibidos)
	var alcance = raio_passeio * (3.0 if saindo else 1.0)
	for i in 12:
		var longe = global_position + Vector2.from_angle(randf() * TAU) * randf_range(alcance * 0.3, alcance)
		var ponto = house.ponto_na_casa(longe)
		if not cabe_em(ponto) or house.comodo_proibido(ponto, comodos_proibidos):
			continue
		if not passeio_casa and not saindo and house.comodo_em(ponto) != comodo:
			continue
		if saindo or caminho_permitido(ponto, comodo):
			return ponto
	return Vector2.INF

# o caminho até lá não passa por cômodo proibido nem, sem passeio_casa, por outro cômodo
func caminho_permitido(ate: Vector2, comodo: String) -> bool:
	var house = GameManager.house
	var rota = NavigationServer2D.map_get_path(get_world_2d().navigation_map, global_position, ate, true, 1)
	for i in range(1, rota.size()):
		var trecho = rota[i - 1].distance_to(rota[i])
		var passos = int(trecho / 30.0) + 1
		for j in passos + 1:
			var ponto = rota[i - 1].lerp(rota[i], j / float(passos))
			if house.comodo_proibido(ponto, comodos_proibidos):
				return false
			if not passeio_casa and house.comodo_em(ponto) != comodo:
				return false
	return true

func mover_passeio(destino: Vector2, passo: float) -> void:
	andar_pelo_caminho(destino, passo)

# cada fantasma vira do jeito dele (o desenho de cada um olha pra um lado)
func virar_para(_direcao: Vector2) -> void:
	pass

# a recarga de uma ação fica cheia (enquanto ela ainda está acontecendo) ou zera (não deu certo)
func segurar_recarga(metodo: StringName) -> void:
	for acao in acoes:
		if acao.metodo == metodo:
			recarga_restante[acao] = acao.recarga

func liberar_recarga(metodo: StringName) -> void:
	for acao in acoes:
		if acao.metodo == metodo:
			recarga_restante[acao] = 0.0

# anda um passo até o destino seguindo a malha de navegação (por padrão, a camada 1 da casa),
# então não atravessa parede. recalcula o caminho quando o destino muda mais de 8 px
# (ou quando ficou um quadro sem andar, porque aí o caminho guardado é de outra viagem)
func andar_pelo_caminho(destino: Vector2, passo: float, camadas: int = 1) -> void:
	var quadro = Engine.get_physics_frames()
	if caminho.is_empty() or quadro - quadro_caminho > 1 or destino_caminho.distance_to(destino) > 8.0:
		destino_caminho = destino
		caminho = NavigationServer2D.map_get_path(get_world_2d().navigation_map, global_position, destino, true, camadas)
		indice_caminho = 0
	while indice_caminho < caminho.size() and global_position.distance_to(caminho[indice_caminho]) < 1.0:
		indice_caminho += 1
	quadro_caminho = quadro
	# sem caminho, fica parado; acabando o caminho, o último trecho até o destino é curto
	if caminho.is_empty():
		return
	var proximo = caminho[indice_caminho] if indice_caminho < caminho.size() else destino
	global_position = global_position.move_toward(proximo, passo)

func npc_mais_perto() -> Npc:
	var mais_perto: Npc = null

	for npc in get_tree().get_nodes_in_group("npc"):
		if not no_meu_comodo(npc.global_position):
			continue
		if mais_perto == null or global_position.distance_to(npc.global_position) < global_position.distance_to(mais_perto.global_position):
			mais_perto = npc

	return mais_perto
