extends CanvasLayer
## Diálogo simples com nome, texto e avanço por tecla.
## As falas ficam em dados/dialogos para editar sem mexer no código.
signal dialogo_terminou
var falas: Array = []
var indice: int = 0

func iniciar(novas_falas: Array) -> void:
    falas = novas_falas
    indice = 0
    visible = true
    _mostrar()

func _mostrar() -> void:
    if indice >= falas.size():
        visible = false
        dialogo_terminou.emit()
        return
    var fala: Dictionary = falas[indice]
    $Painel/Nome.text = fala.get("nome", "")
    $Painel/Texto.text = fala.get("texto", "")

func avancar() -> void:
    indice += 1
    _mostrar()
