extends CharacterBody3D
## Monstro do capítulo 1: persegue o irmão mais próximo, ataca de perto e sofre dano.
## Usa AnimatedSprite3D (idle/walk/attack) com colisão real em 3D.

signal morreu

@export var nome_monstro: String = "Lobo"
@export var vida_maxima: int = 60
@export var dano: int = 8
@export var velocidade: float = 2.6
@export var alcance: float = 1.55
@export var recarga_ataque: float = 1.05
@export var raio_deteccao: float = 0.0

var vida: int
var alvo: Node3D
var _alerta: bool = false
var _recarga: float = 0.0
var _empurrao: Vector3 = Vector3.ZERO
var _flash: float = 0.0
var _ataque_tempo: float = 0.0
var _morto: bool = false

@onready var _sprite: AnimatedSprite3D = get_node_or_null("Sprite") as AnimatedSprite3D
@onready var _rotulo: Label3D = get_node_or_null("Rotulo") as Label3D


func _ready() -> void:
	vida = vida_maxima
	add_to_group("inimigos")
	_atualizar_rotulo()
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation("idle"):
		_sprite.play("idle")


func _physics_process(delta: float) -> void:
	if _morto:
		return
	_recarga = maxf(_recarga - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	_ataque_tempo = maxf(_ataque_tempo - delta, 0.0)

	if _sprite != null:
		_sprite.modulate = Color(1.0, 0.35, 0.25) if _flash > 0.0 else Color(1.0, 1.0, 1.0)

	var perseguido := alvo if (alvo != null and is_instance_valid(alvo)) else _irmao_mais_proximo()
	var movimento := Vector3.ZERO
	var andando := false

	if perseguido != null:
		var diferenca := perseguido.global_position - global_position
		diferenca.y = 0.0
		var distancia := diferenca.length()
		if raio_deteccao > 0.0 and not _alerta:
			if distancia <= raio_deteccao:
				_alerta = true
			else:
				perseguido = null
	if perseguido != null:
		var diferenca := perseguido.global_position - global_position
		diferenca.y = 0.0
		var distancia := diferenca.length()
		if distancia > 0.01:
			var direcao := diferenca.normalized()
			if _sprite != null and absf(direcao.x) > 0.05:
				# Os frames do pack olham para a direita; espelha quando anda para a esquerda.
				_sprite.flip_h = direcao.x < 0.0
			if distancia > alcance:
				movimento = direcao * velocidade
				andando = true
			elif _recarga <= 0.0:
				_recarga = recarga_ataque
				_ataque_tempo = 0.38
				_tocar_animacao("attack")
				if perseguido.has_method("receber_dano"):
					perseguido.receber_dano(dano, global_position)

	if _ataque_tempo <= 0.0:
		_tocar_animacao("walk" if andando else "idle")

	_empurrao = _empurrao.move_toward(Vector3.ZERO, 12.0 * delta)
	velocity.x = movimento.x + _empurrao.x
	velocity.z = movimento.z + _empurrao.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= 22.0 * delta
	move_and_slide()


func receber_dano(valor: int, origem: Vector3 = Vector3.ZERO) -> void:
	if _morto:
		return
	_alerta = true
	vida -= valor
	_flash = 0.16
	if origem != Vector3.ZERO:
		empurrar_de(origem, 4.5)
	_atualizar_rotulo()
	if vida <= 0:
		_morto = true
		morreu.emit()
		queue_free()


func empurrar_de(origem: Vector3, forca: float = 5.5) -> void:
	if _morto:
		return
	var afastar := global_position - origem
	afastar.y = 0.0
	if afastar != Vector3.ZERO:
		_empurrao = afastar.normalized() * forca
		_recarga = maxf(_recarga, 0.55)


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


func _tocar_animacao(nome: String) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(nome):
		return
	if _sprite.animation != nome or not _sprite.is_playing():
		_sprite.play(nome)


func _atualizar_rotulo() -> void:
	if _rotulo != null:
		_rotulo.text = "%s\n%d" % [nome_monstro, maxi(vida, 0)]
