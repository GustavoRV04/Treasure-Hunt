extends Area3D
## Flecha do Kael: voa reta, acerta o primeiro inimigo e some.
## Modelo provisório (caixinha alongada); trocar a malha depois.

var direcao: Vector3 = Vector3(0.0, 0.0, -1.0)
var velocidade: float = 15.0
var dano: int = 8
var _tempo_vida: float = 1.6


func _ready() -> void:
	body_entered.connect(_ao_acertar)


func _physics_process(delta: float) -> void:
	global_position += direcao * velocidade * delta
	_tempo_vida -= delta
	if _tempo_vida <= 0.0:
		queue_free()


func _ao_acertar(corpo: Node3D) -> void:
	if corpo.is_in_group("inimigos") and corpo.has_method("receber_dano"):
		corpo.receber_dano(dano, global_position - direcao)
		queue_free()
