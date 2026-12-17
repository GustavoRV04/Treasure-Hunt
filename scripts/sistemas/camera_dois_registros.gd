extends Camera2D
## Câmera em dois registros: exploração mais baixa e perto,
## combate mais de cima e longe para ler distância e mira.
@export var zoom_exploracao: float = 2.4
@export var zoom_combate: float = 1.6
var em_combate: bool = false

func _ready() -> void:
    position_smoothing_enabled = true
    position_smoothing_speed = 6.0
    zoom = Vector2.ONE * zoom_exploracao

func entrar_combate() -> void:
    em_combate = true
    _animar_zoom(zoom_combate)

func sair_combate() -> void:
    em_combate = false
    _animar_zoom(zoom_exploracao)

func _animar_zoom(alvo: float) -> void:
    var tween := create_tween()
    tween.tween_property(self, "zoom", Vector2.ONE * alvo, 0.6)
