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
var lider_referencia: CharacterBody3D = null
var deve_seguir: bool = false
var em_dialogo: bool = false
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

# Navegação inteligente e destravamento automático do irmão companheiro
var _rastro_lider: Array[Vector3] = []
var _tempo_preso: float = 0.0
var _lado_desvio: int = 0
var _tempo_desvio: float = 0.0

# Movimentação ociosa natural do companheiro fora de combate (pausada em diálogos)
var _lider_parado_tempo: float = 0.0
var _passeio_ativo: bool = false
var _passeio_alvo: Vector3 = Vector3.ZERO
var _passeio_espera: float = 1.4
var _passeio_duracao: float = 0.0
var _dialogo_plugin_ativo: bool = false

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
	_conectar_dialogue_manager()


func _conectar_dialogue_manager() -> void:
	var dm := get_node_or_null("/root/DialogueManager")
	if dm == null:
		return
	if dm.has_signal("dialogue_started") and not dm.dialogue_started.is_connected(_ao_dialogo_plugin_iniciar):
		dm.dialogue_started.connect(_ao_dialogo_plugin_iniciar)
	if dm.has_signal("dialogue_ended") and not dm.dialogue_ended.is_connected(_ao_dialogo_plugin_encerrar):
		dm.dialogue_ended.connect(_ao_dialogo_plugin_encerrar)


func _ao_dialogo_plugin_iniciar(_resource = null) -> void:
	_dialogo_plugin_ativo = true
	_cancelar_passeio_ocioso()
	velocity = Vector3.ZERO


func _ao_dialogo_plugin_encerrar(_resource = null) -> void:
	_dialogo_plugin_ativo = false
	_lider_parado_tempo = 0.0
	_passeio_espera = randf_range(2.0, 3.6)


func _esta_em_dialogo() -> bool:
	return em_dialogo or _dialogo_plugin_ativo


func _cancelar_passeio_ocioso() -> void:
	_passeio_ativo = false
	_lider_parado_tempo = 0.0
	_passeio_duracao = 0.0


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
	if _esta_em_dialogo():
		_cancelar_passeio_ocioso()
		defendendo = false
	elif _esquiva_tempo > 0.0:
		_esquiva_tempo -= delta
		movimento = _esquiva_direcao * velocidade * 2.6
		_correndo = true
	elif controlado:
		_rastro_lider.clear()
		_tempo_preso = 0.0
		_lado_desvio = 0
		_cancelar_passeio_ocioso()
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
		movimento = _calcular_movimento_companheiro(delta)

	_empurrao = _empurrao.move_toward(Vector3.ZERO, 14.0 * delta)
	velocity.x = movimento.x + _empurrao.x
	velocity.z = movimento.z + _empurrao.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= 22.0 * delta
	var pos_antes := global_position
	move_and_slide()
	if deve_seguir and not _esta_em_dialogo():
		_verificar_companheiro_preso(delta, pos_antes, movimento)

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


func _caminho_livre(de_pos: Vector3, para_pos: Vector3) -> bool:
	var mundo := get_world_3d()
	if mundo == null:
		return true
	var d := para_pos - de_pos
	if d.length_squared() < 0.04:
		return true
	var consulta := PhysicsRayQueryParameters3D.create(
		de_pos + Vector3(0.0, 0.58, 0.0),
		para_pos + Vector3(0.0, 0.58, 0.0),
		1
	)
	var excluir: Array[RID] = [get_rid()]
	if lider_referencia != null and is_instance_valid(lider_referencia):
		excluir.append(lider_referencia.get_rid())
	consulta.exclude = excluir
	return mundo.direct_space_state.intersect_ray(consulta).is_empty()


func _alvo_seguro_ao_lado_lider() -> Vector3:
	if lider_referencia == null or not is_instance_valid(lider_referencia):
		return posicao_alvo_companheiro
	var base := lider_referencia.global_position
	var olhar_raw: Vector3 = lider_referencia.get("direcao_olhar")
	var olhar := Vector3(olhar_raw.x, 0.0, olhar_raw.z)
	if olhar.length_squared() < 0.01:
		olhar = Vector3(0.0, 0.0, 1.0)
	else:
		olhar = olhar.normalized()
	var lado := Vector3(-olhar.z, 0.0, olhar.x)
	var sinal := 1.0
	if (global_position - base).dot(lado) < 0.0:
		sinal = -1.0

	var candidatos: Array[Vector3] = [
		base + lado * sinal * 0.95 - olhar * 0.25,
		base - lado * sinal * 0.95 - olhar * 0.25,
		base - olhar * 0.9,
		base + lado * sinal * 0.65 - olhar * 0.55,
		base - lado * sinal * 0.65 - olhar * 0.55,
	]
	for cand in candidatos:
		if _caminho_livre(base, cand):
			return cand
	return base


func _atualizar_rastro_lider() -> void:
	if lider_referencia == null or not is_instance_valid(lider_referencia):
		return
	var pos_l := lider_referencia.global_position
	if _rastro_lider.is_empty():
		_rastro_lider.append(pos_l)
		return
	var ultimo := _rastro_lider[_rastro_lider.size() - 1]
	if ultimo.distance_to(pos_l) >= 0.55:
		_rastro_lider.append(pos_l)
		if _rastro_lider.size() > 26:
			_rastro_lider.pop_front()

	# Descarta pontos já alcançados ou ultrapassados pelo companheiro
	while _rastro_lider.size() > 1:
		var pt := _rastro_lider[0]
		var diff_h := Vector3(pt.x - global_position.x, 0.0, pt.z - global_position.z)
		if diff_h.length() <= 0.75 and absf(pt.y - global_position.y) <= 1.2:
			_rastro_lider.pop_front()
		else:
			break


func _desviar_obstaculo_frente(dir_desejada: Vector3, delta: float) -> Vector3:
	_tempo_desvio = maxf(_tempo_desvio - delta, 0.0)
	var dist_sonda := 1.05
	var bloqueado_frente := not _caminho_livre(global_position, global_position + dir_desejada * dist_sonda)
	if not bloqueado_frente and not is_on_wall():
		if _tempo_desvio <= 0.0:
			_lado_desvio = 0
		return dir_desejada

	var angulos := [35.0, 65.0, 95.0, 125.0]
	var ordem_lados: Array[int] = [1, -1]
	if _lado_desvio != 0:
		ordem_lados = [_lado_desvio, -_lado_desvio]

	for ang in angulos:
		var rad := deg_to_rad(ang)
		for s in ordem_lados:
			var cand_dir := dir_desejada.rotated(Vector3.UP, rad * float(s)).normalized()
			if _caminho_livre(global_position, global_position + cand_dir * 1.15):
				_lado_desvio = s
				_tempo_desvio = 0.45
				return cand_dir

	# Se está encostado de frente numa parede plana, desliza pela tangente da parede
	if is_on_wall():
		var n := get_wall_normal()
		n.y = 0.0
		if n.length_squared() > 0.01:
			n = n.normalized()
			var tang := Vector3(-n.z, 0.0, n.x)
			if tang.dot(dir_desejada) < 0.0:
				tang = -tang
			return (tang + n * 0.25).normalized()
	return dir_desejada


func _chao_seguro_em(ponto: Vector3, y_ref: float) -> bool:
	var mundo := get_world_3d()
	if mundo == null:
		return true
	var consulta := PhysicsRayQueryParameters3D.create(
		Vector3(ponto.x, y_ref + 0.65, ponto.z),
		Vector3(ponto.x, y_ref - 0.85, ponto.z),
		1
	)
	var excluir: Array[RID] = [get_rid()]
	if lider_referencia != null and is_instance_valid(lider_referencia):
		excluir.append(lider_referencia.get_rid())
	consulta.exclude = excluir
	var hit := mundo.direct_space_state.intersect_ray(consulta)
	if hit.is_empty():
		return false
	var pos_hit: Vector3 = hit["position"]
	return absf(pos_hit.y - y_ref) <= 0.32


func _escolher_ponto_passeio_ocioso() -> bool:
	if lider_referencia == null or not is_instance_valid(lider_referencia):
		return false
	var base := lider_referencia.global_position
	for _i in range(8):
		var ang := randf_range(0.0, TAU)
		var raio := randf_range(1.15, 2.55)
		var cand := Vector3(base.x + cos(ang) * raio, base.y, base.z + sin(ang) * raio)
		if cand.distance_to(global_position) < 0.75:
			continue
		if _caminho_livre(base, cand) and _caminho_livre(global_position, cand) and _chao_seguro_em(cand, base.y):
			_passeio_alvo = cand
			_passeio_ativo = true
			_passeio_duracao = randf_range(1.8, 2.7)
			return true
	return false


func _atualizar_passeio_ocioso(delta: float) -> Vector3:
	_lider_parado_tempo += delta
	if _lider_parado_tempo < 1.8:
		return Vector3.ZERO

	if _passeio_ativo:
		_passeio_duracao -= delta
		var diff := _passeio_alvo - global_position
		diff.y = 0.0
		var dist := diff.length()
		if dist <= 0.28 or _passeio_duracao <= 0.0:
			_passeio_ativo = false
			_passeio_espera = randf_range(2.4, 4.6)
			# Olha casualmente para o líder ou para os arredores ao parar
			if lider_referencia != null and is_instance_valid(lider_referencia) and randf() < 0.55:
				var para_l := lider_referencia.global_position - global_position
				para_l.y = 0.0
				if para_l.length_squared() > 0.04:
					direcao_olhar = para_l.normalized()
			return Vector3.ZERO
		var dir := _desviar_obstaculo_frente(diff / dist, delta)
		direcao_olhar = dir
		return dir * (velocidade * 0.44)

	_passeio_espera -= delta
	if _passeio_espera <= 0.0:
		if randf() < 0.28:
			# Às vezes apenas vira o rosto para observar o ambiente sem sair do lugar
			var ang := randf_range(0.0, TAU)
			direcao_olhar = Vector3(cos(ang), 0.0, sin(ang))
			_passeio_espera = randf_range(2.0, 3.6)
		else:
			if not _escolher_ponto_passeio_ocioso():
				_passeio_espera = randf_range(1.8, 3.0)
	return Vector3.ZERO


func _calcular_movimento_companheiro(delta: float) -> Vector3:
	_atualizar_rastro_lider()
	var alvo_formacao := _alvo_seguro_ao_lado_lider()
	var alvo_atual := alvo_formacao

	var tem_lider := lider_referencia != null and is_instance_valid(lider_referencia)
	var dist_lider := global_position.distance_to(lider_referencia.global_position) if tem_lider else global_position.distance_to(alvo_formacao)
	var diff_y_lider := absf(global_position.y - lider_referencia.global_position.y) if tem_lider else 0.0

	# Se estiver muito longe ou em outro nível sem alcançar, resgata em ponto seguro ao lado do líder
	if tem_lider and (dist_lider > 9.5 or diff_y_lider > 3.2):
		_cancelar_passeio_ocioso()
		_resgatar_perto_lider()
		return Vector3.ZERO

	# Fora de combate e sem diálogo: se o líder estiver parado por perto, o irmão dá pequenas voltas naturais
	var lider_parado := tem_lider and (not bool(lider_referencia.get("_movendo"))) and lider_referencia.velocity.length_squared() < 0.04
	if modo_exploracao and not _esta_em_dialogo() and lider_parado and dist_lider <= 3.6 and diff_y_lider <= 0.45:
		if _passeio_ativo or _lider_parado_tempo >= 1.8:
			return _atualizar_passeio_ocioso(delta)
		# Enquanto aguarda o tempo inicial, termina de chegar perto do líder se ainda estiver longe da formação
		if global_position.distance_to(alvo_formacao) <= 0.65:
			return _atualizar_passeio_ocioso(delta)
	else:
		_cancelar_passeio_ocioso()

	# Em espaço aberto com linha limpa, caminha diretamente ao lado do líder; se houver obstáculo, segue o rastro real do líder
	if not _caminho_livre(global_position, alvo_formacao) and not _rastro_lider.is_empty():
		# Escolhe o ponto mais avançado do rastro com linha limpa para cortar curvas suavemente
		var escolhido := _rastro_lider[0]
		for i in range(_rastro_lider.size() - 1, -1, -1):
			if _caminho_livre(global_position, _rastro_lider[i]):
				escolhido = _rastro_lider[i]
				# Remove pontos anteriores já pulados
				while _rastro_lider.size() > 1 and _rastro_lider[0] != escolhido:
					_rastro_lider.pop_front()
				break
		alvo_atual = escolhido

	var diferenca := alvo_atual - global_position
	diferenca.y = 0.0
	var distancia := diferenca.length()
	if distancia <= 0.38:
		_tempo_preso = 0.0
		return Vector3.ZERO

	var direcao := _desviar_obstaculo_frente(diferenca / distancia, delta)
	direcao_olhar = direcao
	var lider_correndo := tem_lider and bool(lider_referencia.get("_correndo"))
	var mult_vel := 1.68 if (dist_lider > 2.6 or lider_correndo) else 1.22
	if dist_lider > 2.2:
		_correndo = true
	return direcao * minf(velocidade * mult_vel, maxf(distancia * 4.2, velocidade * 0.95))


func _verificar_companheiro_preso(delta: float, pos_antes: Vector3, mov_desejado: Vector3) -> void:
	if mov_desejado.length_squared() < 0.25:
		_tempo_preso = maxf(_tempo_preso - delta * 2.0, 0.0)
		return
	var avancou := Vector2(global_position.x - pos_antes.x, global_position.z - pos_antes.z).length()
	if avancou < 0.45 * delta:
		if _passeio_ativo:
			_passeio_ativo = false
			_passeio_espera = randf_range(1.6, 3.0)
			return
		_tempo_preso += delta
		if _tempo_preso >= 0.40 and _rastro_lider.size() > 1:
			# Tenta descartar um ponto obstruído do rastro antes de resgatar
			_rastro_lider.pop_front()
		if _tempo_preso >= 0.95:
			_resgatar_perto_lider()
	else:
		_tempo_preso = maxf(_tempo_preso - delta * 1.8, 0.0)


func _resgatar_perto_lider() -> void:
	_tempo_preso = 0.0
	_lado_desvio = 0
	_rastro_lider.clear()
	velocity = Vector3.ZERO
	if lider_referencia != null and is_instance_valid(lider_referencia):
		var seguro := _alvo_seguro_ao_lado_lider()
		global_position = Vector3(seguro.x, lider_referencia.global_position.y + 0.1, seguro.z)
	else:
		global_position = posicao_alvo_companheiro + Vector3(0.0, 0.1, 0.0)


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
	var plano := Plane(Vector3.UP, global_position.y + 0.65)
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
		disparar_flecha.emit(global_position + Vector3.UP * 0.78 + direcao * 0.5, direcao, dano)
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
	_rastro_lider.clear()
	_tempo_preso = 0.0
	_lado_desvio = 0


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
			_faisca_bloqueio.position = Vector3(dir_flat.x * 0.4, 0.78, dir_flat.z * 0.4)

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
			_anim.speed_scale = 0.72 if _passeio_ativo else (1.3 if _correndo else 1.0)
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
