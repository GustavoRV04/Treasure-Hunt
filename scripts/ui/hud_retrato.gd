extends Control
## HUD do Treasure Hunt: retrato hi-bit do irmão ativo SEM fundo atrás do retrato,
## ficando machucado conforme perde vida (inteiro, ferido e muito ferido).
## Ao trocar de irmão com Tab, muda imediatamente para Dante ou Kael.

const LIMITE_MACHUCADO := 0.66
const LIMITE_MUITO_FERIDO := 0.33

const CAMINHOS_RETRATOS := {
	"Dante": [
		"res://assets/hud-modelos/personagens-feridos/recortados/dante_saudavel.png",
		"res://assets/hud-modelos/personagens-feridos/recortados/dante_ferido.png",
		"res://assets/hud-modelos/personagens-feridos/recortados/dante_muito_ferido.png",
	],
	"Kael": [
		"res://assets/hud-modelos/personagens-feridos/recortados/kael_saudavel.png",
		"res://assets/hud-modelos/personagens-feridos/recortados/kael_ferido.png",
		"res://assets/hud-modelos/personagens-feridos/recortados/kael_muito_ferido.png",
	],
}

var _nome: String = "Dante"
var _estado: int = 0 # 0 inteiro, 1 machucado, 2 muito ferido
var _texturas: Dictionary = {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for personagem in CAMINHOS_RETRATOS.keys():
		var lista: Array[Texture2D] = []
		for caminho in CAMINHOS_RETRATOS[personagem]:
			var tex := load(caminho) as Texture2D
			lista.append(tex)
		_texturas[personagem] = lista
	queue_redraw()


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
	var lista = _texturas.get(_nome, null)
	if lista is Array and _estado < lista.size() and lista[_estado] != null:
		var tex: Texture2D = lista[_estado]
		var lado := minf(size.x, size.y)
		var x0 := (size.x - lado) * 0.5
		var y0 := size.y - lado
		# Sombra suave no contorno sem nenhuma caixa ou fundo atrás do retrato.
		draw_texture_rect(tex, Rect2(x0 + 3.0, y0 + 3.0, lado, lado), false, Color(0.0, 0.0, 0.0, 0.45))
		draw_texture_rect(tex, Rect2(x0, y0, lado, lado), false, Color.WHITE)
		return

	# Fallback simples caso alguma textura ainda não tenha sido importada.
	var centro := size.x * 0.5
	var cor_manto := Color(0.13, 0.25, 0.55) if _nome == "Dante" else Color(0.15, 0.42, 0.25)
	draw_circle(Vector2(centro, 50.0), 28.0, Color(0.87, 0.66, 0.51))
	draw_rect(Rect2(centro - 38.0, 78.0, 76.0, 86.0), cor_manto)
