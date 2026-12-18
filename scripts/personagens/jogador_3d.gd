extends CharacterBody3D
## Irmão jogável em 3D/HD-2D com AnimatedSprite3D direcional (ou Sprite3D),
## colisão real e suporte a modo exploração e combate.
##
## Controles do líder:
## - Movimento: WASD ou setas; Shift corre (exploração) ou esquiva (combate).
## - Combate: Botão Esquerdo do mouse (ou Espaço/J) ataca.
## - Dante: segurar Botão Direito do mouse defende ataques inimigos (defesa nos
##   primeiros 0,28s faz bloqueio perfeito e empurra o monstro).
## - Kael: flecha dispara na direção do mouse com assistência automática em cone
##   (retícula no chão indica quando a mira travou num monstro).
## - Tab troca o líder.

signal disparar_flecha(origem: Vector3, direcao: Vector3, dano: int)
signal bloqueou_ataque(perfeito: bool)
signal caiu(nome: String)

@export var nome_personagem: String = "Dante"
@export var eh_arqueiro: bool = false
@export var modo_exploracao: bool = false
@export var velocidade: float = 4.4
@export var vida_maxima: int = 100
@export var dano: int = 14
@export var alcance_espada: float = 2.2
@export var recarga_ataque: float = 0.45
@export var alcance_arco: float = 18.0
@export var angulo_assistencia_arco_graus: float = 26.0
@export var raio_assistencia_cursor: float = 2.3

var vida: int
var controlado: bool = false
var direcao_olhar: Vector3 = Vector3(0.0, 0.0, 1.0)
var posicao_alvo_companheiro: Vector3 = Vector3.ZERO
var deve_seguir: bool = false
var defendendo: bool = false

var _recarga: float = 0.0
var _esquiva_tempo: float = 0.0
var _esquiva_recarga: float = 0.0
var _esquiva_direcao: Vector3 = Vector3.ZERO
var _invulneravel: float = 0.0
var _empurrao: Vector3 = Vector3.ZERO
var _flash: float = 0.0
var _flash_bloqueio: float = 0.0
var _janela_aparar: float = 0.0
var _arma_tempo: float = 0.0
var _passo_tempo: float = 0.0
var _movendo: bool = false
var _correndo: bool = false
var _sprite_y_base: float = 0.86

var _faisca_bloqueio: OmniLight3D = null
var _mira_arqueiro: MeshInstance3D = null
var _mira_material: StandardMaterial3D = null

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
	if not eh_arqueiro:
		_criar_faisca_bloqueio()
	else:
		_criar_mira_arqueiro()


func _criar_faisca_bloqueio() -> void:
	# Sem parede/escudo flutuante: apenas uma faísca metálica rápida na lâmina ao aparar golpe!
	_faisca_bloqueio = OmniLight3D.new()
	_faisca_bloqueio.name = "FaiscaBloqueio"
	_faisca_bloqueio.light_color = Color(1.0, 0.90, 0.55)
	_faisca_bloqueio.light_energy = 4.2
	_faisca_bloqueio.omni_range = 3.2
	_faisca_bloqueio.visible = false
	add_child(_faisca_bloqueio)


func _criar_mira_arqueiro() -> void:
	_mira_arqueiro = MeshInstance3D.new()
	_mira_arqueiro.name = "MiraArqueiroVisual"
	_mira_arqueiro.top_level = true
	var malha := TorusMesh.new()
	malha.inner_radius = 0.34
	malha.outer_radius = 0.46
	malha.rings = 16
	malha.ring_segments = 8
	_mira_material = StandardMaterial3D.new()
	_mira_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mira_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mira_material.albedo_color = Color(0.45, 0.92, 0.55, 0.55)
	malha.material = _mira_material
	_mira_arqueiro.mesh = malha
	_mira_arqueiro.visible = false
	add_child(_mira_arqueiro)


func _unhandled_input(event: InputEvent) -> void:
	if not controlado or modo_exploracao:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if not defendendo:
				atacar(true)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and not eh_arqueiro:
			if mb.pressed and _esquiva_tempo <= 0.0:
				defendendo = true
				_janela_aparar = 0.28
				_virar_para_mouse()
			elif not mb.pressed:
				defendendo = false
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var tecla := (event as InputEventKey).keycode
		if tecla == KEY_SPACE or tecla == KEY_J:
			if not defendendo:
				atacar(false)
		elif tecla == KEY_SHIFT or tecla == KEY_K:
			esquivar()


func _physics_process(delta: float) -> void:
	_recarga = maxf(_recarga - delta, 0.0)
	_esquiva_recarga = maxf(_esquiva_recarga - delta, 0.0)
	_invulneravel = maxf(_invulneravel - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	_flash_bloqueio = maxf(_flash_bloqueio - delta, 0.0)
	_janela_aparar = maxf(_janela_aparar - delta, 0.0)
	_arma_tempo = maxf(_arma_tempo - delta, 0.0)

	# Sincroniza estado da defesa do Dante (garante desligar se perder controle ou soltar botão)
	if not controlado or modo_exploracao or eh_arqueiro or _esquiva_tempo > 0.0:
		defendendo = false
	else:
		var segurando_dir := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if segurando_dir and not defendendo:
			_janela_aparar = 0.28
		defendendo = segurando_dir

	var movimento := Vector3.ZERO
	_correndo = false
	if _esquiva_tempo > 0.0:
		_esquiva_tempo -= delta
		movimento = _esquiva_direcao * velocidade * 2.6
		_correndo = true
	elif controlado:
		var entrada := _ler_entrada()
		if defendendo:
			_virar_para_mouse()
			if entrada != Vector3.ZERO:
				movimento = entrada * (velocidade * 0.45)
		elif entrada != Vector3.ZERO:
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

	_atualizar_mira_arqueiro()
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


func _obter_mira_mouse() -> Dictionary:
	var vp := get_viewport()
	if vp == null:
		return {"valido": false, "ponto": global_position + direcao_olhar * 4.0, "direcao": direcao_olhar}
	var cam := vp.get_camera_3d()
	if cam == null:
		return {"valido": false, "ponto": global_position + direcao_olhar * 4.0, "direcao": direcao_olhar}
	var mouse_pos := vp.get_mouse_position()
	var origem := cam.project_ray_origin(mouse_pos)
	var normal := cam.project_ray_normal(mouse_pos)
	var plano := Plane(Vector3.UP, global_position.y + 0.85)
	var intersecao = plano.intersects_ray(origem, normal)
	if intersecao == null:
		return {"valido": false, "ponto": global_position + direcao_olhar * 4.0, "direcao": direcao_olhar}
	var ponto: Vector3 = intersecao
	var diff := ponto - global_position
	diff.y = 0.0
	if diff.length_squared() < 0.01:
		return {"valido": true, "ponto": ponto, "direcao": direcao_olhar}
	return {"valido": true, "ponto": ponto, "direcao": diff.normalized()}


func _virar_para_mouse() -> void:
	var mira := _obter_mira_mouse()
	if mira["valido"]:
		direcao_olhar = mira["direcao"]


func _alvo_assistido_pelo_mouse(dir_mouse: Vector3, ponto_mouse: Vector3, alcance: float) -> Node3D:
	var melhor: Node3D = null
	var melhor_pontuacao := INF
	var cos_cone := cos(deg_to_rad(angulo_assistencia_arco_graus))

	for no in get_tree().get_nodes_in_group("inimigos"):
		var inimigo := no as Node3D
		if inimigo == null or not is_instance_valid(inimigo):
			continue
		var para_alvo := inimigo.global_position - global_position
		para_alvo.y = 0.0
		var dist := para_alvo.length()
		if dist < 0.05 or dist > alcance:
			continue
		var dir_alvo := para_alvo / dist
		var alinhamento := dir_mouse.dot(dir_alvo)

		# Distância do inimigo até o ponto exato do cursor no chão
		var diff_cursor := inimigo.global_position - ponto_mouse
		diff_cursor.y = 0.0
		var dist_cursor := diff_cursor.length()

		# Distância perpendicular até a linha de tiro do mouse (somente à frente do Kael)
		var proj := para_alvo.dot(dir_mouse)
		var dist_linha := INF
		if proj > 0.0:
			dist_linha = (para_alvo - dir_mouse * proj).length()

		var dentro_cone := alinhamento >= cos_cone
		var perto_cursor := dist_cursor <= raio_assistencia_cursor and alinhamento >= 0.25
		var perto_linha := dist_linha <= 1.75 and proj > 0.0
		if not (dentro_cone or perto_cursor or perto_linha):
			continue

		# Prioriza o monstro mais próximo da linha do mouse e do cursor
		var pontuacao := dist_linha * 1.45 + dist_cursor * 0.55 + (1.0 - maxf(alinhamento, 0.0)) * 4.5 + dist * 0.08
		if pontuacao < melhor_pontuacao:
			melhor = inimigo
			melhor_pontuacao = pontuacao
	return melhor


func atacar(usando_mouse: bool = true) -> void:
	if _recarga > 0.0 or _esquiva_tempo > 0.0 or defendendo:
		return
	_recarga = recarga_ataque
	_arma_tempo = 0.45 if _anim != null else 0.24

	var mira := _obter_mira_mouse() if usando_mouse else {"valido": false, "ponto": global_position + direcao_olhar * 4.0, "direcao": direcao_olhar}

	if eh_arqueiro:
		# A flecha vai primariamente na direção do mouse, com assistência automática em cone
		var dir_base: Vector3 = mira["direcao"] if mira["valido"] else direcao_olhar
		var ponto_base: Vector3 = mira["ponto"]
		var alvo := _alvo_assistido_pelo_mouse(dir_base, ponto_base, alcance_arco)
		var direcao := dir_base
		if alvo != null:
			var para_alvo := alvo.global_position - global_position
			para_alvo.y = 0.0
			if para_alvo.length_squared() > 0.001:
				direcao = para_alvo.normalized()
		direcao_olhar = direcao
		disparar_flecha.emit(global_position + Vector3.UP * 1.0 + direcao * 0.55, direcao, dano)
	else:
		# Dante gira na direção do mouse ao atacar com botão esquerdo
		if mira["valido"]:
			direcao_olhar = mira["direcao"]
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
	defendendo = false
	var entrada := _ler_entrada()
	_esquiva_direcao = entrada if entrada != Vector3.ZERO else direcao_olhar
	direcao_olhar = _esquiva_direcao
	_esquiva_tempo = 0.22
	_esquiva_recarga = 0.55
	_invulneravel = maxf(_invulneravel, 0.32)


func receber_dano(valor: int, origem: Vector3) -> void:
	if _invulneravel > 0.0:
		return

	# Defesa ativa do Dante com botão direito do mouse
	if defendendo and not eh_arqueiro:
		var para_origem := origem - global_position
		para_origem.y = 0.0
		var arco_frontal := true
		if para_origem.length_squared() > 0.01:
			arco_frontal = direcao_olhar.dot(para_origem.normalized()) >= -0.35
		if arco_frontal:
			var perfeito := _janela_aparar > 0.0
			_flash_bloqueio = 0.28 if perfeito else 0.18
			_invulneravel = 0.38
			var afastar_bloq := global_position - origem
			afastar_bloq.y = 0.0
			if afastar_bloq != Vector3.ZERO:
				_empurrao = afastar_bloq.normalized() * (1.6 if perfeito else 2.6)
			_repelir_atacantes_proximos(8.5 if perfeito else 4.2)
			bloqueou_ataque.emit(perfeito)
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


func _repelir_atacantes_proximos(forca: float) -> void:
	for no in get_tree().get_nodes_in_group("inimigos"):
		var inimigo := no as Node3D
		if inimigo == null or not is_instance_valid(inimigo):
			continue
		if global_position.distance_to(inimigo.global_position) <= 2.8:
			if inimigo.has_method("empurrar_de"):
				inimigo.empurrar_de(global_position, forca)


func restaurar(posicao: Vector3) -> void:
	global_position = posicao
	velocity = Vector3.ZERO
	_empurrao = Vector3.ZERO
	vida = vida_maxima
	_recarga = 0.0
	_esquiva_tempo = 0.0
	_invulneravel = 0.0
	defendendo = false
	_flash_bloqueio = 0.0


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


func _atualizar_mira_arqueiro() -> void:
	if _mira_arqueiro == null:
		return
	var mostrar := eh_arqueiro and controlado and not modo_exploracao
	_mira_arqueiro.visible = mostrar
	if not mostrar:
		return
	var mira := _obter_mira_mouse()
	if not mira["valido"]:
		_mira_arqueiro.visible = false
		return
	var alvo := _alvo_assistido_pelo_mouse(mira["direcao"], mira["ponto"], alcance_arco)
	if alvo != null:
		_mira_arqueiro.global_position = Vector3(alvo.global_position.x, alvo.global_position.y + 0.08, alvo.global_position.z)
		_mira_arqueiro.scale = Vector3(1.35, 1.0, 1.35)
		if _mira_material != null:
			_mira_material.albedo_color = Color(1.0, 0.78, 0.25, 0.78)
	else:
		var pt: Vector3 = mira["ponto"]
		_mira_arqueiro.global_position = Vector3(pt.x, global_position.y + 0.08, pt.z)
		_mira_arqueiro.scale = Vector3(0.95, 1.0, 0.95)
		if _mira_material != null:
			_mira_material.albedo_color = Color(0.45, 0.92, 0.55, 0.50)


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

	if _faisca_bloqueio != null:
		var mostrar_faisca := _flash_bloqueio > 0.0
		_faisca_bloqueio.visible = mostrar_faisca
		if mostrar_faisca:
			var dir_flat := Vector3(direcao_olhar.x, 0.0, direcao_olhar.z)
			if dir_flat.length_squared() < 0.01:
				dir_flat = Vector3(0.0, 0.0, 1.0)
			else:
				dir_flat = dir_flat.normalized()
			_faisca_bloqueio.position = Vector3(dir_flat.x * 0.45, 1.02, dir_flat.z * 0.45)

	if _arma != null:
		if _arma_tempo > 0.0:
			_arma.visible = true
			var progresso := 1.0 - (_arma_tempo / 0.24)
			_arma.rotation.x = -sin(progresso * PI) * 1.6
		else:
			_arma.visible = false
			_arma.rotation.x = 0.0

	if _anim != null:
		if defendendo:
			_anim.speed_scale = 1.2 if _movendo else 1.0
			_tocar_animacao_direcional("guard")
		elif _arma_tempo > 0.0:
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
		elif _flash_bloqueio > 0.0:
			_anim.modulate = Color(1.15, 1.08, 0.82)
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
		elif _flash_bloqueio > 0.0:
			_sprite.modulate = Color(1.0, 0.96, 0.68)
		elif defendendo:
			_sprite.modulate = Color(0.82, 0.92, 1.0)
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
