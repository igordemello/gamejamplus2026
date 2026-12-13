extends CanvasLayer

# tela de carregamento: cobre a tela, carrega a cena numa thread (a janela não trava) e só some
# depois que a cena nova já montou por baixo. fica na raiz, então sobrevive à troca de cena.
# uso: var tela = load("res://scene/carregando.tscn").instantiate(); get_tree().root.add_child(tela); tela.carregar(caminho)

var cena: String = ""
# já pediu pra thread e ainda não trocou
var carregando: bool = false
var progresso: float = 0.0
var mostrado: float = 0.0
var tempo: float = 0.0
var altura_fantasma: float

@onready var fundo: Control = $fundo
@onready var fantasma: Control = $fundo/centro/fantasma
@onready var texto: Label = $fundo/centro/texto
@onready var barra: Control = $fundo/centro/barra

func _ready() -> void:
	barra.draw.connect(desenhar_barra)
	altura_fantasma = fantasma.position.y
	fundo.modulate.a = 0.0

func carregar(caminho: String) -> void:
	cena = caminho
	var tween = create_tween()
	tween.tween_property(fundo, "modulate:a", 1.0, 0.15)
	await tween.finished
	ResourceLoader.load_threaded_request(cena)
	carregando = true

func _process(delta: float) -> void:
	tempo += delta
	fantasma.position.y = altura_fantasma + sin(tempo * 4.0) * 8.0
	texto.text = "Carregando" + ".".repeat(int(tempo * 3.0) % 4)
	mostrado = move_toward(mostrado, progresso, delta * 3.0)
	barra.queue_redraw()
	if not carregando:
		return
	var p = []
	var status = ResourceLoader.load_threaded_get_status(cena, p)
	progresso = p[0]
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		carregando = false
		trocar()
	elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		# a thread falhou: carrega do jeito antigo (trava, mas entra)
		carregando = false
		get_tree().change_scene_to_file(cena)
		sumir()

func trocar() -> void:
	progresso = 1.0
	get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(cena))
	# os primeiros quadros da cena nova (montar, compilar shader) passam por baixo da tela
	for i in 4:
		await get_tree().process_frame
	sumir()

func sumir() -> void:
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween = create_tween()
	tween.tween_property(fundo, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)

# 5 quadradinhos que enchem com o progresso, como o medidor de medo
func desenhar_barra() -> void:
	var lado = 22.0
	var passo = (barra.size.x - lado) / 4.0
	for i in 5:
		var quadrado = Rect2(i * passo, 0.0, lado, lado)
		barra.draw_rect(quadrado, Color(0.86, 0.84, 0.76, 0.2))
		var cheio = clampf(mostrado * 5.0 - i, 0.0, 1.0)
		if cheio > 0.0:
			barra.draw_rect(Rect2(quadrado.position, Vector2(lado * cheio, lado)), Color(0.86, 0.84, 0.76))
