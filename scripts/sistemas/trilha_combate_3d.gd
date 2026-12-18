extends Node3D
## Controlador de trilha 3D/HD-2D com exploração e combate em tempo real (Trilha Sul de Valbrasa).
## Câmera mais alta de combate (regra do projeto), 5 tipos de monstros do Capítulo 1,
## HUD sem barra de vida (retrato machucável + bordas vermelhas) e retorno pelo Portão Norte.

const FlechaScript := preload("res://scripts/sistemas/flecha.gd")
const OclusaoCameraScript := preload("res://scripts/sistemas/oclusao_camera.gd")

@export var nome_area: String = "Trilha Sul de Valbrasa"
@export var deslocamento_camera := Vector3(0.0, 11.2, 11.4)
@export var altura_foco: float = 0.85
@export var suavidade_camera: float = 5.5
@export var limite_camera_x := Vector2(-11.0, 11.0)
@export var limite_camera_z := Vector2(-2.0, 44.0)

var _lider: CharacterBody3D
var _companheiro: CharacterBody3D
var _luzes_fogo: Array[Dictionary] = []
var _portal_proximo: Node3D = null
var _derrotados: int = 0
var _total_monstros: int = 0
var _mensagem: String = ""
var _mensagem_tempo: float = 0.0
var _trocando_cena: bool = false
var _oclusao: Node = null

@onready var _dante: CharacterBody3D = $Dante
@onready var _kael: CharacterBody3D = $Kael
@onready var _camera: Camera3D = $Camera3D
@onready var _retrato = get_node_or_null("HUD/RetratoAtivo")
@onready var _nome_ativo: Label = get_node_or_null("HUD/NomeAtivo") as Label
@onready var _titulo_area: Label = get_node_or_null("HUD/TituloArea") as Label
@onready var _rotulo_estado: Label = get_node_or_null("HUD/Estado") as Label
@onready var _aviso_interacao: Label = get_node_or_null("HUD/AvisoInteracao") as Label
@onready var _bordas = get_node_or_null("HUD/BordasVermelhas")


func _ready() -> void:
	for irmao in [_dante, _kael]:
		irmao.modo_exploracao = false
		irmao.disparar_flecha.connect(_criar_flecha)
		irmao.caiu.connect(_ao_irmao_cair)
		if irmao.has_signal("bloqueou_ataque"):
			irmao.bloqueou_ataque.connect(_ao_dante_bloquear)
		var rotulo := irmao.get_node_or_null("Rotulo") as Node3D
		if rotulo != null:
			rotulo.visible = false

	_aplicar_spawn_e_lider()
	_conectar_monstros()
	_registrar_luzes_fogo()

	if _titulo_area != null:
		_titulo_area.text = nome_area
	if _aviso_interacao != null:
		_aviso_interacao.visible = false

	_posicionar_camera_imediato()
	_oclusao = OclusaoCameraScript.new()
	add_child(_oclusao)
	_oclusao.preparar(self)
	_mostrar_mensagem("Trilha Sul: avance com cuidado. Animais e monstros rondam a estrada.")


func _aplicar_spawn_e_lider() -> void:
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
			_companheiro.global_position = marcador.global_position + Vector3(1.15, 0.0, 0.25)
		EstadoMundo.spawn_destino = ""

	_aplicar_papeis()


func _conectar_monstros() -> void:
	var inimigos := get_tree().get_nodes_in_group("inimigos")
	_total_monstros = inimigos.size()
	for no in inimigos:
		if no.has_signal("morreu") and not no.morreu.is_connected(_ao_monstro_morrer):
			no.morreu.connect(_ao_monstro_morrer)


func _input(event: InputEvent) -> void:
	if _trocando_cena:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_TAB or ke.physical_keycode == KEY_TAB:
			_trocar_lider()
			var vp := get_viewport()
			if vp != null:
				vp.gui_release_focus()
				vp.set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _trocando_cena:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var tecla := (event as InputEventKey).keycode
	if (tecla == KEY_E or tecla == KEY_ENTER or tecla == KEY_KP_ENTER) and _portal_proximo != null:
		get_viewport().set_input_as_handled()
		_ativar_portal(_portal_proximo)
	elif tecla == KEY_R:
		get_viewport().set_input_as_handled()
		_recarregar_trilha()


func _process(delta: float) -> void:
	_mensagem_tempo = maxf(_mensagem_tempo - delta, 0.0)
	_atualizar_companheiro()
	_atualizar_portal_proximo()
	_atualizar_camera(delta)
	if _oclusao != null:
		_oclusao.atualizar(delta, _camera, _lider, _companheiro)
	_animar_luzes_fogo()
	_atualizar_zona()
	_atualizar_hud()


func _trocar_lider() -> void:
	var anterior := _lider
	_lider = _companheiro
	_companheiro = anterior
	EstadoMundo.lider_ativo = _lider.nome_personagem
	_aplicar_papeis()
	_mostrar_mensagem("Líder agora: %s" % _lider.nome_personagem)


func _aplicar_papeis() -> void:
	_lider.controlado = true
	_lider.deve_seguir = false
	_lider.lider_referencia = null
	_companheiro.controlado = false
	_companheiro.deve_seguir = true
	_companheiro.lider_referencia = _lider


func _atualizar_companheiro() -> void:
	_companheiro.lider_referencia = _lider
	var olhar: Vector3 = _lider.direcao_olhar
	var lado := Vector3(-olhar.z, 0.0, olhar.x)
	var sinal := 1.0
	if (_companheiro.global_position - _lider.global_position).dot(lado) < 0.0:
		sinal = -1.0
	_companheiro.posicao_alvo_companheiro = _lider.global_position + lado * sinal * 1.15 - olhar * 0.30


func _atualizar_portal_proximo() -> void:
	var melhor: Node3D = null
	var melhor_dist := INF
	for no in get_tree().get_nodes_in_group("portais_cena"):
		var portal := no as Node3D
		if portal == null:
			continue
		var raio: float = float(portal.get("raio_interacao"))
		var d := _lider.global_position.distance_to(portal.global_position)
		if d <= raio and d < melhor_dist:
			melhor = portal
			melhor_dist = d
	_portal_proximo = melhor
	if _aviso_interacao != null:
		if _portal_proximo != null:
			var texto := String(_portal_proximo.get("texto_acao"))
			_aviso_interacao.text = "[E] %s" % texto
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


func _criar_flecha(origem: Vector3, direcao: Vector3, dano: int) -> void:
	var flecha := Area3D.new()
	flecha.set_script(FlechaScript)
	flecha.direcao = direcao
	flecha.dano = dano
	flecha.collision_layer = 8
	flecha.collision_mask = 5
	var colisao := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 0.24
	colisao.shape = esfera
	flecha.add_child(colisao)
	var malha := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.06, 0.06, 0.7)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.8, 0.35)
	caixa.material = material
	malha.mesh = caixa
	flecha.add_child(malha)
	add_child(flecha)
	flecha.global_position = origem
	flecha.look_at(origem + direcao, Vector3.UP)


func _ao_monstro_morrer() -> void:
	_derrotados += 1
	var restantes := maxi(_total_monstros - _derrotados, 0)
	if restantes == 0:
		_mostrar_mensagem("Trilha Sul limpa! Você pode explorar ou voltar pelo portão ao norte.")
	else:
		_mostrar_mensagem("Monstro derrotado! Restam %d na trilha." % restantes)


func _ao_dante_bloquear(perfeito: bool) -> void:
	if perfeito:
		_mostrar_mensagem("Defesa perfeita! Dante bloqueou e repeliu o ataque!")
	else:
		_mostrar_mensagem("Dante defendeu o ataque!")


func _ao_irmao_cair(nome: String) -> void:
	_mostrar_mensagem("%s caiu! Recuando para a entrada da trilha..." % nome)
	var marcador := get_node_or_null("MarcadoresSpawn/entrada_norte") as Node3D
	var base := marcador.global_position if marcador != null else Vector3(0.0, 0.05, 1.5)
	_dante.restaurar(base + Vector3(-0.6, 0.0, 0.0))
	_kael.restaurar(base + Vector3(0.6, 0.0, 0.2))


func _recarregar_trilha() -> void:
	_trocando_cena = true
	EstadoMundo.spawn_destino = "entrada_norte"
	EstadoMundo.lider_ativo = _lider.nome_personagem
	get_tree().call_deferred("reload_current_scene")


func _atualizar_zona() -> void:
	var z := _lider.global_position.z
	var novo := "Trilha Sul — Portão de Valbrasa"
	if z >= 31.0:
		novo = "Trilha Sul — Clareira das Ruínas"
	elif z >= 16.5:
		novo = "Trilha Sul — Curva das Rochas"
	elif z >= 4.5:
		novo = "Trilha Sul — Estrada da Floresta"
	if novo != nome_area:
		nome_area = novo
		if _titulo_area != null:
			_titulo_area.text = nome_area


func _alvo_foco_camera() -> Vector3:
	var pos := _lider.global_position
	var fx := clampf(pos.x, limite_camera_x.x, limite_camera_x.y)
	var fz := clampf(pos.z, limite_camera_z.x, limite_camera_z.y)
	return Vector3(fx, pos.y + altura_foco, fz)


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
			luz.light_energy = float(item["energia"]) * (0.93 + 0.07 * sin(t + float(item["fase"])))


func _mostrar_mensagem(texto: String) -> void:
	_mensagem = texto
	_mensagem_tempo = 4.0


func _atualizar_hud() -> void:
	var fracao := clampf(float(_lider.vida) / float(maxi(_lider.vida_maxima, 1)), 0.0, 1.0)
	if _retrato != null:
		_retrato.definir(_lider.nome_personagem, fracao)
	if _nome_ativo != null:
		_nome_ativo.text = _lider.nome_personagem
	if _bordas != null:
		var intensidade := clampf((0.66 - fracao) / 0.66, 0.0, 1.0)
		if fracao <= 0.33:
			intensidade *= 0.85 + 0.15 * sin(Time.get_ticks_msec() / 180.0)
		var mat := _bordas.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("intensidade", intensidade)
	if _rotulo_estado != null:
		var restantes := maxi(_total_monstros - _derrotados, 0)
		var texto := "Monstros derrotados: %d / %d  (Restam: %d)" % [_derrotados, _total_monstros, restantes]
		if _mensagem_tempo > 0.0:
			texto += "\n" + _mensagem
		_rotulo_estado.text = texto
