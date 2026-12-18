extends Control

signal voltar

var selecionado: int = 1
var renomeando: bool = false

@onready var lista: VBoxContainer = %lista
@onready var mensagem: Label = %mensagem
@onready var nome: LineEdit = %nome

func _ready() -> void:
	for i in lista.get_child_count():
		lista.get_child(i).pressed.connect(selecionar.bind(i + 1))
	%usar.pressed.connect(usar)
	%renomear.pressed.connect(pedir_confirmacao.bind(true))
	%excluir.pressed.connect(pedir_confirmacao.bind(false))
	%confirmar.pressed.connect(confirmar)
	%cancelar.pressed.connect(cancelar)
	%voltar.pressed.connect(fechar)
	nome.max_length = GameManager.TAMANHO_NOME_SLOT
	nome.text_submitted.connect(func(_texto): confirmar())

# o campo de nome também consome Esc: trata antes dos controles e da pausa
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		fechar()
		get_viewport().set_input_as_handled()

func abrir() -> void:
	selecionado = GameManager.slot_ativo
	cancelar()
	show()
	lista.get_child(selecionado - 1).grab_focus()

func fechar() -> void:
	if %confirmacao.visible:
		cancelar()
		return
	hide()
	voltar.emit()

func selecionar(numero: int) -> void:
	selecionado = numero
	mensagem.text = ""
	atualizar()

func atualizar() -> void:
	for i in lista.get_child_count():
		var numero = i + 1
		var botao: Button = lista.get_child(i)
		var dados = GameManager.slots.get(numero)
		if dados == null:
			botao.text = "Slot %d - Vazio" % numero
		else:
			var ativo = "  -  Em uso" if numero == GameManager.slot_ativo else ""
			var titulo = "Slot %d" % numero
			if dados.nome != titulo:
				titulo += " - " + dados.nome
			botao.text = "%s%s\nFases vencidas: %d   |   Recorde Infinitude: %s" % [
				titulo, ativo, dados.fases_vencidas.size(), GameManager.numero(dados.recorde)]
		botao.set_pressed_no_signal(numero == selecionado)
		botao.disabled = %confirmacao.visible
	var existe = GameManager.slots.has(selecionado)
	var em_uso = selecionado == GameManager.slot_ativo
	%usar.text = "Em uso" if em_uso else ("Carregar" if existe else "Criar e usar")
	%usar.disabled = em_uso or GameManager.saves_bloqueados
	%renomear.disabled = not existe or GameManager.saves_bloqueados
	%excluir.disabled = not existe or GameManager.saves_bloqueados
	if GameManager.saves_bloqueados:
		mensagem.text = "Não foi possível ler os saves."

func usar() -> void:
	var ok = GameManager.carregar_slot(selecionado) if GameManager.slots.has(selecionado) else GameManager.criar_slot(selecionado)
	mensagem.text = "Slot carregado." if ok else "Não foi possível salvar a alteração."
	atualizar()

func pedir_confirmacao(renomear: bool) -> void:
	renomeando = renomear
	var dados = GameManager.slots[selecionado]
	%acoes.hide()
	%confirmacao.show()
	nome.visible = renomeando
	%confirmar.text = "Salvar" if renomeando else "Excluir"
	if renomeando:
		%pergunta.text = "Novo nome do slot"
		nome.text = dados.nome
		nome.grab_focus()
		nome.select_all()
	else:
		%pergunta.text = "Excluir o slot %d? O progresso dele será perdido." % selecionado
		if selecionado == GameManager.slot_ativo:
			%pergunta.text += "\n" + ("Um novo slot vazio ficará ativo." if GameManager.slots.size() == 1 else "Outro slot ficará ativo.")
		%cancelar.grab_focus()
	mensagem.text = ""
	atualizar()

func cancelar() -> void:
	%confirmacao.hide()
	%acoes.show()
	mensagem.text = ""
	atualizar()
	if is_visible_in_tree():
		lista.get_child(selecionado - 1).grab_focus()

func confirmar() -> void:
	if not %confirmacao.visible:
		return
	var ok: bool
	var apagando_ativo = not renomeando and selecionado == GameManager.slot_ativo
	var reiniciando = apagando_ativo and GameManager.slots.size() == 1
	if renomeando:
		if nome.text.strip_edges().is_empty():
			mensagem.text = "Digite um nome para o slot."
			return
		ok = GameManager.renomear_slot(selecionado, nome.text)
	else:
		ok = GameManager.excluir_slot(selecionado)
	if not ok:
		mensagem.text = "Não foi possível salvar a alteração."
		return
	if apagando_ativo:
		selecionado = GameManager.slot_ativo
	cancelar()
	mensagem.text = "Nome alterado." if renomeando else ("Slot reiniciado." if reiniciando else "Slot excluído.")
