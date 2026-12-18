extends CharacterBody3D
## Irmão jogável em 3D/HD-2D com AnimatedSprite3D direcional (ou Sprite3D),
## colisão real e suporte a modo exploração e combate.
##
## Controles do líder: WASD ou setas andam, Shift corre (exploração) ou esquiva
## (combate), Espaço ou J ataca (combate). Tab troca o líder.

signal disparar_flecha(origem: Vector3, direcao: Vector3, dano: int)
signal caiu(nome: String)

@export var nome_personagem: String = "Dante"
@export var eh_arqueiro: bool = false
@export var modo_exploracao: bool = false
@export var velocidade: float = 4.4
@export var vida_maxima: int = 100
@export var dano: int = 14
@export var alcance_espada: float = 2.0
@export var recarga_ataque: float = 0.45

var vida: int
var controlado: bool = false
var direcao_olhar: Vector3 = Vector3(0.0, 0.0, 1.0)
var posicao_alvo_companheiro: Vector3 = Vector3.ZERO
var deve_seguir: bool = false

var _recarga: float = 0.0
var _esquiva_tempo: float = 0.0
var _esquiva_recarga: float = 0.0
var _esquiva_direcao: Vector3 = Vector3.ZERO
var _invulneravel: float = 0.0
var _empurrao: Vector3 = Vector3.ZERO
var _flash: float = 0.0
var _arma_tempo: float = 0.0
var _passo_tempo: float = 0.0
var _movendo: bool = false
var _correndo: bool = false
var _sprite_y_base: float = 0.86

@onready var _visual: Node3D = $Visual
@onready var _anim: AnimatedSprite3D = get_node_or_null("Visual/Animacao") as AnimatedSprite3D
@onready var _sprite: Sprite3D = get_node_or_null("Visual/Sprite") as Sprite3D
@onready var _arma_pivo: Node3D = get_node_or_null("Visual/ArmaPivo") as Node3D
@onready var _arma: Node3D = get_node_or_null("Visual/ArmaPivo/Arma") as Node3D
@onready var _corpo: MeshInstance3D = get_node_or_null("Visual/Corpo") as MeshInstance3D
@onready var _indicador_lider: Node3D = get_node_or_null("IndicadorLider") as Node3D


func _ready() -> void:
	vida = vida_maxima
	floor_snap_length = 0.28
	add_to_group("irmaos")
	if _sprite != null:
		_sprite_y_base = _sprite.position.y


func _unhandled_input(event: InputEvent) -> void:
	if not controlado or modo_exploracao:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var tecla := (event as InputEventKey).keycode
		if tecla == KEY_SPACE or tecla == KEY_J:
			atacar()
		elif tecla == KEY_SHIFT or tecla == KEY_K:
			esquivar()


func _physics_process(delta: float) -> void:
	_recarga = maxf(_recarga - delta, 0.0)
	_esquiva_recarga = maxf(_esquiva_recarga - delta, 0.0)
	_invulneravel = maxf(_invulneravel - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	_arma_tempo = maxf(_arma_tempo - delta, 0.0)

	var movimento := Vector3.ZERO
	_correndo = false
	if _esquiva_tempo > 0.0:
		_esquiva_tempo -= delta
		movimento = _esquiva_direcao * velocidade * 2.6
		_correndo = true
	elif controlado:
		var entrada := _ler_entrada()
		if entrada != Vector3.ZERO:
			direcao_olhar = entrada
			var vel_atual := velocidade
			if modo_exploracao and Input.is_key_pressed(KEY_SHIFT):
				vel_atual *= 1.55
				_correndo = true
			movimento = entrada * vel_atual
	elif deve_seguir:
		var diferenca := posicao_alvo_companheiro - global_position
		diferenca.y = 0.0
		var distancia := diferenca.length()
		if distancia > 0.35:
			var direcao := diferenca.normalized()
			direcao_olhar = direcao
			movimento = direcao * minf(velocidade * 1.15, distancia * 4.0)

	_empurrao = _empurrao.move_toward(Vector3.ZERO, 14.0 * delta)
	velocity.x = movimento.x + _empurrao.x
	velocity.z = movimento.z + _empurrao.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= 22.0 * delta
	move_and_slide()

	_movendo = movimento.length_squared() > 0.05
	if _movendo:
		_passo_tempo += delta * (14.0 if _correndo else 11.0)
	else:
		_passo_tempo = 0.0

	var angulo_alvo := atan2(-direcao_olhar.x, -direcao_olhar.z)
	if _arma_pivo != null:
		_arma_pivo.rotation.y = lerp_angle(_arma_pivo.rotation.y, angulo_alvo, minf(delta * 14.0, 1.0))
	elif _visual != null and _sprite == null and _anim == null:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, angulo_alvo, minf(delta * 14.0, 1.0))

	_atualizar_visual()


func _ler_entrada() -> Vector3:
	var x := 0.0
	var z := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		z += 1.0
	var entrada := Vector3(x, 0.0, z)
	return entrada.normalized() if entrada != Vector3.ZERO else Vector3.ZERO


func atacar() -> void:
	if _recarga > 0.0 or _esquiva_tempo > 0.0:
		return
	_recarga = recarga_ataque
	_arma_tempo = 0.45 if _anim != null else 0.24
	if eh_arqueiro:
		var direcao := direcao_olhar
		var alvo := _inimigo_mais_proximo(14.0)
		if alvo != null:
			direcao = alvo.global_position - global_position
			direcao.y = 0.0
			if direcao != Vector3.ZERO:
				direcao = direcao.normalized()
				direcao_olhar = direcao
		disparar_flecha.emit(global_position + Vector3.UP * 1.0 + direcao * 0.55, direcao, dano)
	else:
		var alvo := _inimigo_mais_proximo(alcance_espada)
		if alvo != null:
			var para_alvo := alvo.global_position - global_position
			para_alvo.y = 0.0
			if para_alvo != Vector3.ZERO:
				direcao_olhar = para_alvo.normalized()
			if alvo.has_method("receber_dano"):
				alvo.receber_dano(dano, global_position)
	if _anim != null:
		_tocar_animacao_direcional("attack", true)


func esquivar() -> void:
	if _esquiva_recarga > 0.0 or _esquiva_tempo > 0.0:
		return
	var entrada := _ler_entrada()
	_esquiva_direcao = entrada if entrada != Vector3.ZERO else direcao_olhar
	direcao_olhar = _esquiva_direcao
	_esquiva_tempo = 0.22
	_esquiva_recarga = 0.55
	_invulneravel = maxf(_invulneravel, 0.32)


func receber_dano(valor: int, origem: Vector3) -> void:
	if _invulneravel > 0.0:
		return
	vida -= valor
	_invulneravel = 0.6
	_flash = 0.18
	var afastar := global_position - origem
	afastar.y = 0.0
	if afastar != Vector3.ZERO:
		_empurrao = afastar.normalized() * 5.0
	if vida <= 0:
		caiu.emit(nome_personagem)


func restaurar(posicao: Vector3) -> void:
	global_position = posicao
	velocity = Vector3.ZERO
	_empurrao = Vector3.ZERO
	vida = vida_maxima
	_recarga = 0.0
	_esquiva_tempo = 0.0
	_invulneravel = 0.0


func _inimigo_mais_proximo(alcance: float) -> Node3D:
	var melhor: Node3D = null
	var melhor_distancia := alcance
	for no in get_tree().get_nodes_in_group("inimigos"):
		var inimigo := no as Node3D
		if inimigo == null:
			continue
		var distancia := global_position.distance_to(inimigo.global_position)
		if distancia <= melhor_distancia:
			if not eh_arqueiro:
				var para_alvo := (inimigo.global_position - global_position).normalized()
				if direcao_olhar.dot(para_alvo) < -0.15 and distancia > 1.0:
					continue
			melhor = inimigo
			melhor_distancia = distancia
	return melhor


func _direcao_cardeal() -> Dictionary:
	if absf(direcao_olhar.x) >= absf(direcao_olhar.z):
		return {"sufixo": "east", "flip_h": direcao_olhar.x < 0.0}
	elif direcao_olhar.z < 0.0:
		return {"sufixo": "north", "flip_h": false}
	return {"sufixo": "south", "flip_h": false}


func _tocar_animacao_direcional(prefixo: String, reiniciar: bool = false) -> void:
	if _anim == null or _anim.sprite_frames == null:
		return
	var dir := _direcao_cardeal()
	_anim.flip_h = dir["flip_h"]
	var nome := "%s_%s" % [prefixo, dir["sufixo"]]
	if not _anim.sprite_frames.has_animation(nome):
		return
	if reiniciar or _anim.animation != nome or not _anim.is_playing():
		_anim.play(nome)


func _atualizar_visual() -> void:
	if _indicador_lider != null:
		_indicador_lider.visible = controlado

	if _arma != null:
		if _arma_tempo > 0.0:
			_arma.visible = true
			var progresso := 1.0 - (_arma_tempo / 0.24)
			_arma.rotation.x = -sin(progresso * PI) * 1.6
		else:
			_arma.visible = false
			_arma.rotation.x = 0.0

	if _anim != null:
		if _arma_tempo > 0.0:
			_anim.speed_scale = 1.0
			_tocar_animacao_direcional("attack")
		elif _movendo:
			_anim.speed_scale = 1.3 if _correndo else 1.0
			_tocar_animacao_direcional("run")
		else:
			_anim.speed_scale = 1.0
			_tocar_animacao_direcional("idle")
		if _flash > 0.0:
			_anim.modulate = Color(1.0, 0.3, 0.25)
		elif _esquiva_tempo > 0.0:
			_anim.modulate = Color(0.75, 0.9, 1.0, 0.8)
		elif controlado:
			_anim.modulate = Color(1.0, 1.0, 1.0)
		else:
			_anim.modulate = Color(0.84, 0.86, 0.9)
	elif _sprite != null:
		if absf(direcao_olhar.x) > 0.08:
			_sprite.flip_h = direcao_olhar.x < 0.0
		var salto := absf(sin(_passo_tempo)) * 0.06 if _passo_tempo > 0.0 else 0.0
		_sprite.position.y = _sprite_y_base + salto
		if _flash > 0.0:
			_sprite.modulate = Color(1.0, 0.3, 0.25)
		elif _esquiva_tempo > 0.0:
			_sprite.modulate = Color(0.75, 0.9, 1.0, 0.8)
		elif controlado:
			_sprite.modulate = Color(1.0, 1.0, 1.0)
		else:
			_sprite.modulate = Color(0.75, 0.78, 0.82)
	elif _corpo != null:
		var material := _corpo.material_override as StandardMaterial3D
		if material != null and material.has_meta("cor_base"):
			if _flash > 0.0:
				material.albedo_color = Color(1.0, 0.25, 0.2)
			elif controlado:
				material.albedo_color = material.get_meta("cor_base")
			else:
				var base: Color = material.get_meta("cor_base")
				material.albedo_color = base.darkened(0.35)
