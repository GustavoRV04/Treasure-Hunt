extends CharacterBody3D
## Guarda inimigo de treino: persegue o irmão mais próximo e ataca de perto.
## Modelo provisório (cápsula vermelha); trocar Visual pelo sprite/modelo
## definitivo depois, mantendo Colisao e este script.

signal morreu

@export var vida_maxima: int = 80
@export var dano: int = 8
@export var velocidade: float = 2.3
@export var alcance_ataque: float = 1.45
@export var recarga_ataque: float = 1.0

var vida: int
var _recarga: float = 0.0
var _empurrao: Vector3 = Vector3.ZERO
var _flash: float = 0.0
var _morto: bool = false

@onready var _visual: Node3D = $Visual
@onready var _corpo: MeshInstance3D = $Visual/Corpo
@onready var _rotulo: Label3D = $Rotulo


func _ready() -> void:
	vida = vida_maxima
	add_to_group("inimigos")
	_atualizar_rotulo()


func _physics_process(delta: float) -> void:
	if _morto:
		return
	_recarga = maxf(_recarga - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	var material := _corpo.material_override as StandardMaterial3D
	if material != null:
		material.albedo_color = Color(1.0, 0.85, 0.3) if _flash > 0.0 else Color(0.55, 0.16, 0.14)

	var alvo := _irmao_mais_proximo()
	var movimento := Vector3.ZERO
	if alvo != null:
		var diferenca := alvo.global_position - global_position
		diferenca.y = 0.0
		var distancia := diferenca.length()
		if distancia > 0.01:
			var direcao := diferenca.normalized()
			_visual.rotation.y = lerp_angle(
				_visual.rotation.y, atan2(-direcao.x, -direcao.z), minf(delta * 10.0, 1.0)
			)
			if distancia > alcance_ataque:
				movimento = direcao * velocidade
			elif _recarga <= 0.0:
				_recarga = recarga_ataque
				if alvo.has_method("receber_dano"):
					alvo.receber_dano(dano, global_position)
				# ANIMAÇÃO: tocar aqui o ataque do guarda.

	_empurrao = _empurrao.move_toward(Vector3.ZERO, 12.0 * delta)
	velocity.x = movimento.x + _empurrao.x
	velocity.z = movimento.z + _empurrao.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= 22.0 * delta
	move_and_slide()


func receber_dano(valor: int, origem: Vector3) -> void:
	if _morto:
		return
	vida -= valor
	_flash = 0.15
	var afastar := global_position - origem
	afastar.y = 0.0
	if afastar != Vector3.ZERO:
		_empurrao = afastar.normalized() * 4.5
	_atualizar_rotulo()
	if vida <= 0:
		_morto = true
		morreu.emit()
		queue_free()


func _irmao_mais_proximo() -> Node3D:
	var melhor: Node3D = null
	var melhor_distancia := INF
	for no in get_tree().get_nodes_in_group("irmaos"):
		var irmao := no as Node3D
		if irmao == null:
			continue
		var distancia := global_position.distance_to(irmao.global_position)
		if distancia < melhor_distancia:
			melhor = irmao
			melhor_distancia = distancia
	return melhor


func _atualizar_rotulo() -> void:
	_rotulo.text = "Guarda\n%d" % maxi(vida, 0)
