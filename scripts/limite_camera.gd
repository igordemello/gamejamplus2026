@tool
extends ReferenceRect
# o limite da câmera da fase: ela nunca mostra nada fora dele.
# fica sempre na proporção da tela, então ele é a vista do zoom mais afastado e o meio dele é o meio da câmera nesse zoom.
# a largura manda: a altura acompanha sozinha. só aparece no editor, com uma cruz marcando o meio

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		var altura = size.x * ProjectSettings.get_setting("display/window/size/viewport_height") / ProjectSettings.get_setting("display/window/size/viewport_width")
		if not is_equal_approx(size.y, altura):
			size.y = altura

func _draw() -> void:
	if Engine.is_editor_hint() or not editor_only:
		draw_line(Vector2(size.x / 2.0, 0.0), Vector2(size.x / 2.0, size.y), border_color, border_width)
		draw_line(Vector2(0.0, size.y / 2.0), Vector2(size.x, size.y / 2.0), border_color, border_width)
