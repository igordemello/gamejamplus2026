@tool
extends EditorPlugin

# A arte desenhada no Aseprite: o .aseprite, a cena que recebe as camadas dele
# e onde o (0, 0) do Aseprite fica nela.
# Toda vez que o editor ganha foco (voltando do Aseprite), exporta o que mudou e atualiza a cena.
const FASES = {
	"res://assets/aseprite/Casa.aseprite": ["res://scene/fases/casa/casa_level.tscn", Vector2(112, -57)],
	"res://assets/aseprite/Hospital.aseprite": ["res://scene/fases/hospital/hospital_level.tscn", Vector2.ZERO],
	"res://assets/aseprite/Hub.aseprite": ["res://scene/hub.tscn", Vector2.ZERO],
}
const Fase = preload("res://addons/fase_aseprite/fase_aseprite.gd")

var ocupado: bool = false

func _enter_tree() -> void:
	conferir.call_deferred()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		conferir()

func conferir() -> void:
	if ocupado:
		return
	ocupado = true
	for arquivo in FASES:
		if FileAccess.file_exists(arquivo) and Fase.exportar(arquivo):
			await importar(arquivo)
			atualizar_level(arquivo, FASES[arquivo][0], FASES[arquivo][1])
			Fase.limpar(arquivo)
			EditorInterface.get_resource_filesystem().scan()
	ocupado = false

# espera o Godot importar os PNGs novos (o .import aparece quando termina; no máximo 20 s)
func importar(arquivo: String) -> void:
	var fs = EditorInterface.get_resource_filesystem()
	var fim = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < fim:
		await get_tree().process_frame
		if fs.is_scanning():
			continue
		if Fase.dados(arquivo).camadas.all(func(c): return FileAccess.file_exists("%s/%s/%s.png.import" % [Fase.pasta(arquivo), c.grupo, c.nome])):
			return
		# a varredura que estava rodando pode ter começado antes do Aseprite salvar: varre de novo
		fs.scan()
	push_warning("fase_aseprite: os PNGs demoraram pra importar")

func atualizar_level(arquivo: String, cena: String, origem: Vector2) -> void:
	var aberta = EditorInterface.get_edited_scene_root()
	if aberta and aberta.scene_file_path == cena:
		# a cena está aberta: mexe nela mesmo e deixa pra você salvar
		Fase.atualizar(aberta, arquivo, origem)
		EditorInterface.mark_scene_as_unsaved()
	else:
		Fase.atualizar_arquivo(arquivo, cena, origem)
		if cena in EditorInterface.get_open_scenes():
			EditorInterface.reload_scene_from_path(cena)
	print("fase_aseprite: %s atualizado com %s" % [cena, arquivo.get_file()])
