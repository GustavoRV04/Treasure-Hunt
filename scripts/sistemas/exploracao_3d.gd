extends Node3D
## Controlador de exploração HD-2D (Valbrasa e cidades pacíficas).
## Câmera baixa/frontal em perspectiva estilo Octopath Traveler, com oscilação
## nas luzes de fogo/lanternas, títulos dinâmicos por distrito e diálogo com NPCs (E).
## Tab troca o irmão líder; o outro acompanha sempre ao lado.

@export var nome_area: String = "Valbrasa — Praça Central"
@export var usar_distritos_valbrasa: bool = true
@export var deslocamento_camera := Vector3(0.0, 7.2, 14.2)
@export var altura_foco: float = 1.2
@export var suavidade_camera: float = 5.5
@export var limite_camera_x := Vector2(-28.0, 28.0)
@export var limite_camera_z := Vector2(-5.5, 22.0)

var _lider: CharacterBody3D
var _companheiro: CharacterBody3D
var _luzes_fogo: Array[Dictionary] = []
var _npc_proximo: Node3D = null
var _portal_proximo: Node3D = null
var _em_dialogo: bool = false
var _falas_atuais: Array = []
var _indice_fala: int = 0
var _trocando_cena: bool = false

@onready var _dante: CharacterBody3D = $Dante
@onready var _kael: CharacterBody3D = $Kael
@onready var _camera: Camera3D = $Camera3D
@onready var _retrato = get_node_or_null("HUD/RetratoAtivo")
@onready var _nome_ativo: Label = get_node_or_null("HUD/NomeAtivo") as Label
@onready var _titulo_area: Label = get_node_or_null("HUD/TituloArea") as Label
@onready var _aviso_interacao: Label = get_node_or_null("HUD/AvisoInteracao") as Label
@onready var _painel_dialogo: PanelContainer = get_node_or_null("HUD/PainelDialogo") as PanelContainer
@onready var _dialogo_nome: Label = get_node_or_null("HUD/PainelDialogo/Margem/Caixa/NomeFala") as Label
@onready var _dialogo_texto: Label = get_node_or_null("HUD/PainelDialogo/Margem/Caixa/TextoFala") as Label


func _ready() -> void:
	for irmao in [_dante, _kael]:
		irmao.modo_exploracao = true
		var rotulo := irmao.get_node_or_null("Rotulo") as Node3D
		if rotulo != null:
			rotulo.visible = false
	if EstadoMundo.lider_ativo == "Kael":
		_lider = _kael
		_companheiro = _dante
	else:
		_lider = _dante
		_companheiro = _kael
	if EstadoMundo.spawn_destino != "":
		var marcador := get_node_or_null("MarcadoresSpawn/" + EstadoMundo.spawn_destino) as Node3D
		if marcador != null:
			_lider.global_position = marcador.global_position
			_companheiro.global_position = marcador.global_position + Vector3(1.15, 0.0, 0.2)
		EstadoMundo.spawn_destino = ""
	_aplicar_papeis()
	if _titulo_area != null:
		_titulo_area.text = nome_area
	if _painel_dialogo != null:
		_painel_dialogo.visible = false
	if _aviso_interacao != null:
		_aviso_interacao.visible = false
	_posicionar_camera_imediato()
	_registrar_luzes_fogo()


func _unhandled_input(event: InputEvent) -> void:
	if _trocando_cena:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var tecla := (event as InputEventKey).keycode
	if _em_dialogo:
		if tecla == KEY_E or tecla == KEY_ENTER or tecla == KEY_KP_ENTER or tecla == KEY_SPACE:
			_avancar_dialogo()
			get_viewport().set_input_as_handled()
		elif tecla == KEY_ESCAPE:
			_encerrar_dialogo()
			get_viewport().set_input_as_handled()
		return
	if tecla == KEY_TAB:
		_trocar_lider()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_E or tecla == KEY_ENTER or tecla == KEY_KP_ENTER:
		if _portal_proximo != null and (_npc_proximo == null or _lider.global_position.distance_to(_portal_proximo.global_position) < _lider.global_position.distance_to(_npc_proximo.global_position)):
			get_viewport().set_input_as_handled()
			_ativar_portal(_portal_proximo)
		elif _npc_proximo != null:
			get_viewport().set_input_as_handled()
			_iniciar_dialogo(_npc_proximo)
		elif _portal_proximo != null:
			get_viewport().set_input_as_handled()
			_ativar_portal(_portal_proximo)


func _process(delta: float) -> void:
	if not _em_dialogo:
		_atualizar_companheiro()
		_atualizar_npc_proximo()
	_atualizar_camera(delta)
	_animar_luzes_fogo()
	_atualizar_distrito()
	_atualizar_hud()


func _trocar_lider() -> void:
	var anterior := _lider
	_lider = _companheiro
	_companheiro = anterior
	EstadoMundo.lider_ativo = _lider.nome_personagem
	_aplicar_papeis()


func _aplicar_papeis() -> void:
	_lider.controlado = not _em_dialogo
	_lider.deve_seguir = false
	_companheiro.controlado = false
	_companheiro.deve_seguir = not _em_dialogo


func _atualizar_companheiro() -> void:
	var olhar: Vector3 = _lider.direcao_olhar
	var lado := Vector3(-olhar.z, 0.0, olhar.x)
	var sinal := 1.0
	if (_companheiro.global_position - _lider.global_position).dot(lado) < 0.0:
		sinal = -1.0
	var alvo := _lider.global_position + lado * sinal * 1.15 - olhar * 0.35
	if _companheiro.global_position.distance_to(alvo) > 7.5 or absf(_companheiro.global_position.y - _lider.global_position.y) > 2.4:
		_companheiro.global_position = _lider.global_position - olhar * 0.9 + Vector3(0.0, 0.15, 0.0)
	_companheiro.posicao_alvo_companheiro = alvo


func _atualizar_npc_proximo() -> void:
	var melhor_npc: Node3D = null
	var melhor_dist_npc := 2.7
	for no in get_tree().get_nodes_in_group("npcs_falantes"):
		var npc := no as Node3D
		if npc == null:
			continue
		var d := _lider.global_position.distance_to(npc.global_position)
		if d < melhor_dist_npc:
			melhor_npc = npc
			melhor_dist_npc = d
	_npc_proximo = melhor_npc

	var melhor_portal: Node3D = null
	var melhor_dist_portal := INF
	for no in get_tree().get_nodes_in_group("portais_cena"):
		var portal := no as Node3D
		if portal == null:
			continue
		var raio: float = float(portal.get("raio_interacao"))
		var d := _lider.global_position.distance_to(portal.global_position)
		if d <= raio and d < melhor_dist_portal:
			melhor_portal = portal
			melhor_dist_portal = d
	_portal_proximo = melhor_portal

	if _aviso_interacao != null:
		if _em_dialogo:
			_aviso_interacao.visible = false
		elif _portal_proximo != null and (_npc_proximo == null or melhor_dist_portal < melhor_dist_npc):
			var texto := String(_portal_proximo.get("texto_acao"))
			_aviso_interacao.text = "[E] %s" % texto
			_aviso_interacao.visible = true
		elif _npc_proximo != null:
			var nome := String(_npc_proximo.get("nome_npc"))
			_aviso_interacao.text = "[E] Conversar com %s" % nome
			_aviso_interacao.visible = true
		else:
			_aviso_interacao.visible = false


func _ativar_portal(portal: Node3D) -> void:
	var destino := String(portal.get("cena_destino"))
	if destino == "":
		return
	_trocando_cena = true
	EstadoMundo.spawn_destino = String(portal.get("spawn_destino"))
	EstadoMundo.lider_ativo = _lider.nome_personagem
	get_tree().call_deferred("change_scene_to_file", destino)


func _iniciar_dialogo(npc: Node3D) -> void:
	if not npc.has_method("obter_falas"):
		return
	var falas: Array = npc.obter_falas()
	if falas.is_empty():
		return
	_falas_atuais = falas
	_indice_fala = 0
	_em_dialogo = true
	_lider.controlado = false
	_lider.velocity = Vector3.ZERO
	_companheiro.deve_seguir = false
	_companheiro.velocity = Vector3.ZERO
	if _aviso_interacao != null:
		_aviso_interacao.visible = false
	if _painel_dialogo != null:
		_painel_dialogo.visible = true
	_mostrar_fala_atual()


func _mostrar_fala_atual() -> void:
	if _indice_fala >= _falas_atuais.size():
		_encerrar_dialogo()
		return
	var fala: Dictionary = _falas_atuais[_indice_fala]
	if _dialogo_nome != null:
		_dialogo_nome.text = str(fala.get("nome", ""))
	if _dialogo_texto != null:
		_dialogo_texto.text = str(fala.get("texto", ""))


func _avancar_dialogo() -> void:
	_indice_fala += 1
	_mostrar_fala_atual()


func _encerrar_dialogo() -> void:
	_em_dialogo = false
	_falas_atuais = []
	if _painel_dialogo != null:
		_painel_dialogo.visible = false
	_aplicar_papeis()


func _atualizar_distrito() -> void:
	if not usar_distritos_valbrasa:
		return
	var pos := _lider.global_position
	var novo_titulo := "Valbrasa — Praça Central"
	if pos.x >= 30.0:
		novo_titulo = "Valbrasa — Mansão do Ancião Orsino (Colina Alta)"
	elif pos.x >= 18.5 and pos.z < 12.0:
		novo_titulo = "Valbrasa — Escadaria Alta de Orsino"
	elif pos.x <= -19.5 and pos.z < 13.0:
		novo_titulo = "Valbrasa — Lar do Amanhecer"
	elif pos.z >= 13.5 and pos.x <= -11.0:
		novo_titulo = "Valbrasa — Academia de Mercenários"
	elif pos.z >= 13.5 and pos.x >= 10.0:
		novo_titulo = "Valbrasa — Bairro dos Viajantes"
	elif pos.z >= 13.5:
		novo_titulo = "Valbrasa — Portão Sul e Avenida"
	if novo_titulo != nome_area:
		nome_area = novo_titulo
		if _titulo_area != null:
			_titulo_area.text = nome_area


func _alvo_foco_camera() -> Vector3:
	var pos := _lider.global_position
	var foco_x := clampf(pos.x, limite_camera_x.x, limite_camera_x.y)
	var foco_z := clampf(pos.z, limite_camera_z.x, limite_camera_z.y)
	return Vector3(foco_x, pos.y + altura_foco, foco_z)


func _posicionar_camera_imediato() -> void:
	var foco := _alvo_foco_camera()
	_camera.global_position = Vector3(foco.x, _lider.global_position.y, foco.z) + deslocamento_camera
	_camera.look_at(foco, Vector3.UP)


func _atualizar_camera(delta: float) -> void:
	var foco := _alvo_foco_camera()
	var alvo_cam := Vector3(foco.x, _lider.global_position.y, foco.z) + deslocamento_camera
	_camera.global_position = _camera.global_position.lerp(alvo_cam, minf(delta * suavidade_camera, 1.0))
	_camera.look_at(foco, Vector3.UP)


func _registrar_luzes_fogo() -> void:
	var idx := 0
	for no in get_tree().get_nodes_in_group("luz_fogo"):
		var luz := no as OmniLight3D
		if luz != null:
			_luzes_fogo.append({
				"luz": luz,
				"energia": luz.light_energy,
				"fase": float(idx) * 1.7
			})
			idx += 1


func _animar_luzes_fogo() -> void:
	if _luzes_fogo.is_empty():
		return
	var t := Time.get_ticks_msec() * 0.0045
	for item in _luzes_fogo:
		var luz: OmniLight3D = item["luz"]
		if is_instance_valid(luz):
			var base: float = item["energia"]
			var fase: float = item["fase"]
			luz.light_energy = base * (0.93 + 0.07 * sin(t + fase) + 0.04 * sin(t * 2.3 + fase))


func _atualizar_hud() -> void:
	if _retrato != null:
		var fracao := clampf(float(_lider.vida) / float(maxi(_lider.vida_maxima, 1)), 0.0, 1.0)
		_retrato.definir(_lider.nome_personagem, fracao)
	if _nome_ativo != null:
		_nome_ativo.text = _lider.nome_personagem
