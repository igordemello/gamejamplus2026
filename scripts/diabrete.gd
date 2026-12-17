extends Fantasma

const ESTILHACOS = preload("res://scene/estilhacos.tscn")
const CONTORNO_OBJETO = preload("res://assets/contorno_levitavel.gdshader")
# escolhendo o que quebrar: os objetos no alcance ficam com essa borda, o do mouse com a outra
const COR_ALCANCE = Color(1, 0.6, 0.25, 0.85)
const COR_ESCOLHIDO = Color(1, 0.95, 0.75)

@export var velocidade: float = 220.0
# até onde ele vai buscar um objeto quebrável (o jogador escolhe qual)
@export var alcance: float = 500.0
# ponto (local) do peito onde ele segura o objeto
@export var peito: Vector2 = Vector2(0, 3)
@export var altura_levantar: float = 40.0

@export var medo_quebra: int = 30
@export var raio_quebra: float = 220.0
@export var max_assustados: int = 4
@export var tempo_reaparecer: float = 30.0

# cutucada: vai até um dos 4 lados do npc mais perto e cutuca; ele sai correndo pro outro lado
@export var medo_cutucada: int = 26
@export var alcance_cutucada: float = 500.0
@export var distancia_cutucada: float = 48.0
# desiste se não alcançar a pessoa nesse tempo
@export var tempo_max_cutucada: float = 5.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var brasas: CPUParticles2D = $brasas

var alvo: Node2D
var segurando: bool = false
# quanto subiu de verdade com o objeto (menos que altura_levantar se tiver parede em cima)
var altura_subida: float = 0.0
var cutucado: Npc
# lado do npc de onde ele cutuca (esquerda, direita, cima ou baixo)
var lado: Vector2
var tempo_cacando: float = 0.0
var cutucando: bool = false
# os objetos com a borda agora (mirando o Quebrar Objetos)
var contornados: Array = []

func _process(delta: float) -> void:
	super(delta)
	var agora = alcancaveis() if mirando_quebra() else []
	var escolhido = objeto_em(get_global_mouse_position()) if not agora.is_empty() else null
	for objeto in contornados:
		if not agora.has(objeto):
			contornar(objeto, Color(0, 0, 0, 0))
	for objeto in agora:
		contornar(objeto, COR_ESCOLHIDO if objeto == escolhido else COR_ALCANCE)
	contornados = agora

func _exit_tree() -> void:
	for objeto in contornados:
		contornar(objeto, Color(0, 0, 0, 0))
	contornados = []

func mirando_quebra() -> bool:
	var area_jogo = GameManager.house.ui.get_node("area_jogo")
	return area_jogo.mira_fantasma == self and area_jogo.mira_acao.metodo == &"quebrar_objetos"

# sem nada no alcance (ou ocupado) nem começa a mira
func executar(acao: Acao) -> void:
	if acao.metodo == &"quebrar_objetos" and not congelado() and liberada(acao) and recarga_restante.get(acao, 0.0) <= 0.0:
		if ocupado():
			negar()
			return
		if alcancaveis().is_empty():
			onomatopeia("NADA PERTO!", Color(1, 0.6, 0.25))
			negar()
			return
	super(acao)

func mira_valida(acao: Acao, onde: Vector2) -> bool:
	if acao.metodo == &"quebrar_objetos":
		return objeto_em(onde) != null
	return super(acao, onde)

# os quebráveis que dá pra pegar daqui
func alcancaveis() -> Array:
	return get_tree().get_nodes_in_group("quebravel").filter(func(o): return global_position.distance_to(o.global_position) <= alcance)

# o quebrável no alcance com o desenho embaixo do ponto (com uma folguinha); vários, o mais perto do ponto
func objeto_em(onde: Vector2) -> Node2D:
	var melhor: Node2D = null
	for objeto in alcancaveis():
		var desenho = desenho_de(objeto)
		if desenho == null or not desenho.get_rect().grow(10.0).has_point(desenho.to_local(onde)):
			continue
		if melhor == null or onde.distance_to(objeto.global_position) < onde.distance_to(melhor.global_position):
			melhor = objeto
	return melhor

func desenho_de(objeto: Node2D) -> Sprite2D:
	if objeto is Sprite2D:
		return objeto
	var filhos = objeto.find_children("*", "Sprite2D", true, false)
	return filhos[0] if not filhos.is_empty() else null

# borda em volta do objeto (cor transparente tira). o levitável já tem a dele, só troca a cor;
# os outros ganham o shader por enquanto e voltam pro material de antes
func contornar(objeto: Node2D, cor: Color) -> void:
	if not is_instance_valid(objeto):
		return
	if "cor_extra" in objeto:
		objeto.cor_extra = cor
		return
	var desenho = desenho_de(objeto)
	if desenho == null:
		return
	if cor.a <= 0.0:
		if desenho.has_meta("material_antes"):
			desenho.material = desenho.get_meta("material_antes")
			desenho.remove_meta("material_antes")
		return
	if not desenho.has_meta("material_antes"):
		desenho.set_meta("material_antes", desenho.material)
		desenho.material = ShaderMaterial.new()
		desenho.material.shader = CONTORNO_OBJETO
	desenho.material.set_shader_parameter("cor", cor)
	desenho.material.set_shader_parameter("noite", GameManager.house.noite.color)

func _physics_process(delta: float) -> void:
	if is_instance_valid(cutucado) and not cutucando:
		ir_cutucar(delta)
		return
	if segurando or not is_instance_valid(alvo):
		return
	var destino = alvo.global_position - peito
	if global_position.distance_to(destino) <= 4.0:
		pegar()
	else:
		andar_pelo_caminho(destino, velocidade * delta)

# voa até o objeto que o jogador escolheu na mira (sem ponto, o que vai assustar mais gente)
func quebrar_objetos(onde: Vector2 = Vector2.INF) -> bool:
	if ocupado():
		return false
	alvo = melhor_objeto() if onde == Vector2.INF else objeto_em(onde)
	if alvo == null:
		return false
	# já é dele: outro diabrete não vem atrás do mesmo objeto (quebrado, ele fica invisível até reaparecer)
	alvo.remove_from_group("quebravel")
	return true

# mirando, o susto em volta do objeto do mouse (sai onde ele cair); o alcance aparece no contorno dos objetos
func area_de(acao: Acao) -> Dictionary:
	if acao.metodo == &"cutucada":
		return area_comodo(alcance_cutucada)
	var objeto = alvo if is_instance_valid(alvo) else (objeto_em(get_global_mouse_position()) if mirando_quebra() else null)
	return {"centro": objeto.global_position, "raio": raio_quebra} if objeto else {}

func ocupado() -> bool:
	return segurando or is_instance_valid(alvo) or is_instance_valid(cutucado)

func cutucada() -> bool:
	if ocupado():
		return false
	var npc = npc_mais_perto()
	if npc == null or global_position.distance_to(npc.global_position) > alcance_cutucada:
		onomatopeia("NINGUEM AQUI!", Color(1, 0.6, 0.25))
		return false
	cutucado = npc
	lado = escolher_lado(npc)
	tempo_cacando = 0.0
	return true

# o lado mais perto de onde ele está vindo, sem parede ali
func escolher_lado(npc: Npc) -> Vector2:
	var de_onde = npc.global_position.direction_to(global_position)
	var lados = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	lados.sort_custom(func(a, b): return a.dot(de_onde) > b.dot(de_onde))
	for l in lados:
		if not GameManager.house.eh_parede(npc.global_position + l * distancia_cutucada):
			return l
	return lados[0]

# voa até o lado escolhido, na altura da barriga da pessoa
func ir_cutucar(delta: float) -> void:
	tempo_cacando += delta
	if not cutucado.is_in_group("npc") or tempo_cacando > tempo_max_cutucada:
		cutucado = null
		liberar_recarga(&"cutucada")
		negar()
		return
	# dos lados na altura da barriga, por cima da cabeça ou embaixo dos pés
	var destino = cutucado.global_position + Vector2(0, -40) + lado * Vector2(distancia_cutucada, 70)
	if global_position.distance_to(destino) > 6.0:
		andar_pelo_caminho(destino, velocidade * delta)
		return
	# chegou: segura a pessoa um instante, recua e espeta (na frente dela)
	cutucando = true
	z_index = 1
	cutucado.atordoar(0.3)
	var direcao = -lado
	var tween = create_tween()
	tween.tween_property(sprite, "position", -direcao * 10.0, 0.14).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "position", direcao * 16.0, 0.05).set_ease(Tween.EASE_IN)
	tween.tween_callback(espetar.bind(direcao))
	tween.tween_property(sprite, "position", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		cutucado = null
		cutucando = false
		z_index = 0)

func espetar(direcao: Vector2) -> void:
	if not is_instance_valid(cutucado) or not cutucado.is_in_group("npc"):
		return
	Onomatopeia.soltar("TUC!", global_position + direcao * 30.0 + Vector2(0, -30), Color(1, 0.6, 0.25), 3.0)
	var som = GameManager.som.tocar("caveira_pow")
	if som:
		som.pitch_scale = 1.8
	GameManager.house.camera.tremer(3.0)
	GameManager.hitstop(0.04)
	cutucado.tomar_susto("cutucada", medo_cutucada, self)
	# corre reto pro lado contrário de onde veio a cutucada, até bater numa parede
	cutucado.direcao_correr = direcao

# o que, quebrado, assusta mais gente; empatando (ou sem ninguém perto de nenhum), o mais perto dele
func melhor_objeto() -> Node2D:
	var melhor: Node2D = null
	var melhor_nota = Vector2(-1, -INF)
	var npcs = get_tree().get_nodes_in_group("npc")
	for objeto in get_tree().get_nodes_in_group("quebravel"):
		var distancia = global_position.distance_to(objeto.global_position)
		if distancia > alcance:
			continue
		var pega = npcs.filter(func(npc): return objeto.global_position.distance_to(npc.global_position) <= raio_quebra and ve(npc.global_position, objeto.global_position)).size()
		var nota = Vector2(mini(pega, max_assustados), -distancia)
		if nota > melhor_nota:
			melhor_nota = nota
			melhor = objeto
	return melhor

# segura o objeto no peito, sobe e solta
func pegar() -> void:
	segurando = true
	var objeto = alvo
	alvo = null
	objeto.remove_from_group("quebravel")
	# prop que também levita: sai do mouse e volta pro chão antes de ser levado
	if objeto.has_method("ser_pego"):
		objeto.ser_pego()
	# guarda o estado no chão, antes de carregar, girar e deformar o objeto
	var pai_original = objeto.get_parent()
	var transform_original = objeto.transform
	var cor_original = objeto.modulate
	var restaurar = func():
		objeto.reparent(pai_original)
		objeto.transform = transform_original
		objeto.modulate = cor_original
		objeto.add_to_group("quebravel")
		if objeto.has_method("reaparecer"):
			objeto.reaparecer()
	var chao = objeto.global_position
	objeto.reparent(self)
	objeto.position = peito
	sprite.play("carregar")
	brasas.emitting = true

	# também não atravessa parede subindo
	altura_subida = altura_levantar
	while altura_subida > 0.0 and GameManager.house.eh_parede(global_position + Vector2(0, -altura_subida)):
		altura_subida -= 8.0
	altura_subida = maxf(altura_subida, 0.0)
	var tween = create_tween()
	tween.tween_property(self, "global_position:y", global_position.y - altura_subida, 0.45).set_ease(Tween.EASE_OUT)
	tween.tween_callback(soltar.bind(objeto, chao, restaurar))

func soltar(objeto: Node2D, chao: Vector2, restaurar: Callable) -> void:
	objeto.reparent(GameManager.house.y_sort)
	sprite.play("voar")
	brasas.emitting = false

	var queda = create_tween()
	queda.tween_property(objeto, "global_position", chao, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	queda.parallel().tween_property(objeto, "rotation", randf_range(-1.5, 1.5), 0.3)
	queda.tween_callback(quebrar.bind(objeto, restaurar))

	# volta pra altura de antes
	create_tween().tween_property(self, "global_position:y", global_position.y + altura_subida, 0.4)

func quebrar(objeto: Node2D, restaurar: Callable) -> void:
	# parede segura o susto: só quem dá pra ver de onde caiu
	var assustados = get_tree().get_nodes_in_group("npc").filter(
		func(npc): return objeto.global_position.distance_to(npc.global_position) <= raio_quebra and ve(npc.global_position, objeto.global_position)
	)
	assustados.sort_custom(func(a, b): return objeto.global_position.distance_to(a.global_position) < objeto.global_position.distance_to(b.global_position))
	Onomatopeia.soltar("CRASH!", objeto.global_position + Vector2(0, -40), Color(1, 0.6, 0.25), 4.0)
	GameManager.som.tocar("diabrete_quebra")
	var atingidos = assustados.slice(0, max_assustados)
	var medo = medo_em_grupo(medo_quebra, atingidos.size())
	sentir_grupo(atingidos, objeto.global_position)
	for npc in atingidos:
		npc.tomar_susto("quebra", medo, self)

	# posição antes do add_child: os cacos já saem no _ready, e sairiam no canto da casa
	var cacos = ESTILHACOS.instantiate()
	cacos.position = objeto.position
	GameManager.house.y_sort.add_child(cacos)
	GameManager.house.camera.tremer(6.0)

	# estoura e some
	var tween = objeto.create_tween().set_parallel()
	tween.tween_property(objeto, "scale", objeto.scale * 1.6, 0.15)
	tween.tween_property(objeto, "modulate:a", 0.0, 0.15)
	# conserva o nó invisível para restaurar o mesmo objeto, sem duplicar scripts ou sombras
	tween.chain().tween_interval(tempo_reaparecer)
	tween.chain().tween_callback(restaurar)
	segurando = false
