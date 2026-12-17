extends TextureRect
# a etiqueta do tipo do fantasma (na carta e na ficha do npc): a faixa desenhada do tipo,
# com o nome escrito por cima. As quatro artes têm a faixa no mesmo lugar (a região da textura)

const FAIXAS = {
	Fantasma.Tipo.Aparicao: preload("res://assets/UI/etiqueta_aparição.png"),
	Fantasma.Tipo.Poltergeist: preload("res://assets/UI/etiqueta_poltergeist.png"),
	Fantasma.Tipo.Espectro: preload("res://assets/UI/etiqueta_espectro.png"),
	Fantasma.Tipo.Demonio: preload("res://assets/UI/etiqueta_demonio.png"),
}

func mostrar(tipo: int) -> void:
	texture.atlas = FAIXAS[tipo]
	$nome.text = Fantasma.NOME_TIPO[tipo]
