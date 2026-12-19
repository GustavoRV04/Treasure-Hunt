extends Control
## HUD do Treasure Hunt (decisão de Gustavo, 16/12/2026): sem barra de vida
## e sem fundo atrás do retrato. Só o personagem ativo sobre o cenário,
## ficando mais machucado conforme perde vida; ao trocar de irmão, o
## retrato muda para o novo ativo (cada um guarda a própria vida).
##
## Retrato provisório desenhado por código, no mesmo espírito das cápsulas
## do treino de combate. Para o jogo final, trocar este desenho por três
## retratos com fundo transparente por irmão (inteiro, machucado e muito
## ferido) e manter os mesmos limites de estado abaixo.

const LIMITE_MACHUCADO := 0.66
const LIMITE_MUITO_FERIDO := 0.33

var _nome: String = "Dante"
var _estado: int = 0 # 0 inteiro, 1 machucado, 2 muito ferido


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Chamado pelo controlador da cena a cada quadro com o irmão ativo.
func definir(nome_personagem: String, fracao_vida: float) -> void:
	var novo_estado := 0
	if fracao_vida <= LIMITE_MUITO_FERIDO:
		novo_estado = 2
	elif fracao_vida <= LIMITE_MACHUCADO:
		novo_estado = 1
	if nome_personagem != _nome or novo_estado != _estado:
		_nome = nome_personagem
		_estado = novo_estado
		queue_redraw()


func _draw() -> void:
	var eh_dante := _nome == "Dante"
	var cor_manto := Color(0.13, 0.25, 0.55) if eh_dante else Color(0.15, 0.42, 0.25)
	var cor_manto_escuro := cor_manto.darkened(0.35)
	var pele := Color(0.87, 0.66, 0.51)
	var cabelo := Color(0.16, 0.13, 0.11)
	var centro := size.x * 0.5

	# Sombra leve no chão do retrato, sem caixa nem fundo.
	draw_set_transform(Vector2(centro, size.y - 10.0), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, 52.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Manto e tronco.
	draw_colored_polygon(PackedVector2Array([
		Vector2(centro - 58, size.y - 8), Vector2(centro - 44, 92),
		Vector2(centro - 20, 74), Vector2(centro + 20, 74),
		Vector2(centro + 44, 92), Vector2(centro + 58, size.y - 8),
	]), cor_manto)
	draw_colored_polygon(PackedVector2Array([
		Vector2(centro - 20, 74), Vector2(centro + 20, 74),
		Vector2(centro + 14, size.y - 8), Vector2(centro - 14, size.y - 8),
	]), Color(0.42, 0.33, 0.24))
	# Fecho do manto.
	draw_circle(Vector2(centro, 84), 6.0, Color(0.85, 0.68, 0.25))

	# Pescoço e rosto.
	draw_rect(Rect2(centro - 9, 58, 18, 22), pele.darkened(0.12))
	draw_circle(Vector2(centro, 42), 30.0, pele)
	draw_rect(Rect2(centro - 30, 42, 60, 18), pele)

	# Cabelo com a mecha cinzenta dos mestiços.
	draw_colored_polygon(PackedVector2Array([
		Vector2(centro - 32, 44), Vector2(centro - 30, 16),
		Vector2(centro - 8, 6), Vector2(centro + 22, 8),
		Vector2(centro + 32, 24), Vector2(centro + 30, 46),
		Vector2(centro + 18, 30), Vector2(centro - 2, 24),
		Vector2(centro - 20, 30),
	]), cabelo)
	draw_colored_polygon(PackedVector2Array([
		Vector2(centro - 4, 8), Vector2(centro + 8, 9),
		Vector2(centro + 2, 27), Vector2(centro - 8, 25),
	]), Color(0.62, 0.64, 0.66))

	# Olhos: um castanho e um vermelho discreto (traço mestiço).
	draw_circle(Vector2(centro - 12, 46), 3.2, Color(0.25, 0.15, 0.08))
	draw_circle(Vector2(centro + 12, 46), 3.2, Color(0.75, 0.12, 0.10))
	# Sobrancelhas e boca conforme a personalidade.
	if eh_dante:
		draw_line(Vector2(centro - 18, 38), Vector2(centro - 6, 41), cabelo, 3.0)
		draw_line(Vector2(centro + 18, 38), Vector2(centro + 6, 41), cabelo, 3.0)
		draw_line(Vector2(centro - 7, 63), Vector2(centro + 7, 63), Color(0.45, 0.25, 0.20), 3.0)
	else:
		draw_line(Vector2(centro - 18, 39), Vector2(centro - 6, 37), cabelo, 3.0)
		draw_line(Vector2(centro + 18, 39), Vector2(centro + 6, 37), cabelo, 3.0)
		draw_arc(Vector2(centro, 58), 10.0, 0.25, PI - 0.25, 16, Color(0.45, 0.25, 0.20), 3.0)

	if _estado >= 1:
		# Machucado: hematoma na bochecha, corte na testa, rasgo no manto.
		draw_circle(Vector2(centro + 19, 54), 8.0, Color(0.45, 0.20, 0.45, 0.45))
		draw_line(Vector2(centro - 20, 30), Vector2(centro - 11, 38), Color(0.65, 0.10, 0.10), 3.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(centro - 46, 118), Vector2(centro - 30, 126),
			Vector2(centro - 42, 140),
		]), cor_manto_escuro)

	if _estado >= 2:
		# Muito ferido: sangue escorrendo, olho semicerrado, ombro ferido.
		draw_line(Vector2(centro - 15, 36), Vector2(centro - 17, 56), Color(0.70, 0.08, 0.08, 0.85), 4.0)
		draw_circle(Vector2(centro - 19, 54), 9.0, Color(0.45, 0.20, 0.45, 0.5))
		draw_line(Vector2(centro + 6, 46), Vector2(centro + 18, 46), pele.darkened(0.25), 4.0)
		draw_circle(Vector2(centro + 33, 104), 8.0, Color(0.60, 0.08, 0.08, 0.75))
		draw_line(Vector2(centro + 34, 112), Vector2(centro + 31, 136), Color(0.60, 0.08, 0.08, 0.7), 5.0)
