extends Fantasma

const ESTILHACOS = preload("res://scene/estilhacos.tscn")

@export var velocidade: float = 220.0
# até onde ele vai buscar um objeto quebrável
@export var alcance: float = 900.0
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

# voa até o objeto quebrável que vai assustar mais gente
func quebrar_objetos() -> bool:
	if ocupado():
		return false
	alvo = melhor_objeto()
	if alvo == null:
		return false
	# já é dele: outro diabrete não vem atrás do mesmo objeto (quebrado, ele fica invisível até reaparecer)
	alvo.remove_from_group("quebravel")
	return true

# o susto sai onde o objeto cair: mostra em volta do objeto que ele pegaria
func area_de(acao: Acao) -> Dictionary:
	if acao.metodo == &"cutucada":
		return area_comodo(alcance_cutucada)
	var objeto = alvo if is_instance_valid(alvo) else melhor_objeto()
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
		var pega = npcs.filter(func(npc): return objeto.global_position.distance_to(npc.global_position) <= raio_quebra).size()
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
	var assustados = get_tree().get_nodes_in_group("npc").filter(
		func(npc): return objeto.global_position.distance_to(npc.global_position) <= raio_quebra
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
