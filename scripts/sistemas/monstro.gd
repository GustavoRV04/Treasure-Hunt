extends CharacterBody3D
## Monstro do capítulo 1: persegue, ataca de perto e morre.
## Balanceamento provisório, ajustar depois com teste.
@export var nome_monstro: String = "lobo"
@export var vida: int = 45
@export var dano: int = 7
@export var velocidade: float = 2.6
@export var alcance: float = 1.4
var alvo: Node3D
var recarga: float = 0.0

func _physics_process(delta: float) -> void:
    if alvo == null:
        return
    var diferenca := alvo.global_position - global_position
    diferenca.y = 0
    if diferenca.length() > alcance:
        velocity = diferenca.normalized() * velocidade
    else:
        velocity = Vector3.ZERO
        recarga -= delta
        if recarga <= 0.0:
            recarga = 1.1
            if alvo.has_method("receber_dano"):
                alvo.receber_dano(dano)
    move_and_slide()

func receber_dano(valor: int) -> void:
    vida -= valor
    if vida <= 0:
        queue_free()
