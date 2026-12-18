extends Node3D
## Controlador da cena de treino de combate (cenas/cidades/combate_treino_3d.tscn).
## Tab troca o líder, o companheiro segue ao lado, a câmera acompanha o líder,
## R reinicia o treino. O lobo renasce sozinho para continuar testando.
## Regra do capítulo 1: combate apenas contra animais/monstros.

const FlechaScript := preload("res://scripts/sistemas/flecha.gd")
const OclusaoCameraScript := preload("res://scripts/sistemas/oclusao_camera.gd")
const MONSTROS_CAP1 := [
	preload("res://cenas/personagens/monstro_lobo.tscn"),
	preload("res://cenas/personagens/monstro_aranha.tscn"),
	preload("res://cenas/personagens/monstro_slime.tscn"),
	preload("res://cenas/personagens/monstro_morcego.tscn"),
	preload("res://cenas/personagens/monstro_cogumelo.tscn"),
]

var _lider: CharacterBody3D
var _companheiro: CharacterBody3D
var _derrotados: int = 0
var _indice_monstro: int = 0
var _mensagem: String = ""
var _mensagem_tempo: float = 0.0
var _posicao_monstro := Vector3(5.5, 0.1, -2.5)
var _posicoes_iniciais := {}
var _luzes_fogo: Array[Dictionary] = []
var _portal_proximo: Node3D = null
var _trocando_cena: bool = false
var _oclusao: Node = null

@onready var _dante: CharacterBody3D = $Dante
@onready var _kael: CharacterBody3D = $Kael
@onready var _camera: Camera3D = $Camera3D
@onready var _rotulo_estado: Label = $HUD/Estado
@onready var _retrato = $HUD/RetratoAtivo
@onready var _nome_ativo: Label = $HUD/NomeAtivo
@onready var _bordas = $HUD/BordasVermelhas
@onready var _aviso_interacao: Label = get_node_or_null("HUD/AvisoInteracao") as Label


func _ready() -> void:
	_posicoes_iniciais[_dante] = _dante.global_position
	_posicoes_iniciais[_kael] = _kael.global_position
	_lider = _dante
	_companheiro = _kael
	_aplicar_papeis()
	for irmao in [_dante, _kael]:
		irmao.disparar_flecha.connect(_criar_flecha)
		irmao.caiu.connect(_ao_irmao_cair)
		if irmao.has_signal("bloqueou_ataque"):
			irmao.bloqueou_ataque.connect(_ao_dante_bloquear)
	var monstro := get_node_or_null("LoboInimigo")
	if monstro != null:
		_posicao_monstro = monstro.global_position
		monstro.morreu.connect(_ao_monstro_morrer)
	_registrar_luzes_fogo()
	_oclusao = OclusaoCameraScript.new()
	add_child(_oclusao)
	_oclusao.preparar(self)
	if _aviso_interacao != null:
		_aviso_interacao.visible = false
	_mostrar_mensagem("Acampamento Abandonado: enfrente os 5 monstros do Cap. 1 (teclas 1-5 trocam).")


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
	if event is InputEventKey and event.pressed and not event.echo:
		var tecla := (event as InputEventKey).keycode
		if tecla == KEY_R:
			_reiniciar()
		elif (tecla == KEY_E or tecla == KEY_ENTER or tecla == KEY_KP_ENTER) and _portal_proximo != null:
			get_viewport().set_input_as_handled()
			_ativar_portal(_portal_proximo)
		elif tecla == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_trocando_cena = true
			EstadoMundo.spawn_destino = "portao_sul"
			EstadoMundo.lider_ativo = _lider.nome_personagem
			get_tree().call_deferred("change_scene_to_file", "res://cenas/cidades/valbrasa_3d.tscn")
		elif tecla >= KEY_1 and tecla <= KEY_5:
			_trocar_monstro_treino(tecla - KEY_1)


func _process(delta: float) -> void:
	_mensagem_tempo = maxf(_mensagem_tempo - delta, 0.0)
	# Companheiro ao lado do líder, levemente atrás (não em fila).
	var olhar: Vector3 = _lider.direcao_olhar
	var lado := Vector3(-olhar.z, 0.0, olhar.x)
	var sinal := 1.0
	if (_companheiro.global_position - _lider.global_position).dot(lado) < 0.0:
		sinal = -1.0
	_companheiro.posicao_alvo_companheiro = (
		_lider.global_position + lado * sinal * 1.15 - olhar * 0.35
	)
	_atualizar_portal_proximo()
	_animar_luzes_fogo()
	# Câmera alta de combate acompanhando o líder com suavidade dentro da clareira.
	var fx := clampf(_lider.global_position.x, -8.5, 8.5)
	var fz := clampf(_lider.global_position.z, -7.5, 7.5)
	var foco := Vector3(fx, _lider.global_position.y + 0.7, fz)
	var alvo_camera := Vector3(fx, _lider.global_position.y, fz) + Vector3(0.0, 12.0, 10.6)
	_camera.global_position = _camera.global_position.lerp(alvo_camera, minf(delta * 5.0, 1.0))
	_camera.look_at(foco, Vector3.UP)
	if _oclusao != null:
		_oclusao.atualizar(delta, _camera, _lider, _companheiro)
	_atualizar_hud()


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
			_aviso_interacao.text = "[E] %s" % String(_portal_proximo.get("texto_acao"))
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


func _registrar_luzes_fogo() -> void:
	var idx := 0
	for no in get_tree().get_nodes_in_group("luz_fogo"):
		var luz := no as OmniLight3D
		if luz != null:
			_luzes_fogo.append({
				"luz": luz,
				"energia": luz.light_energy,
				"fase": float(idx) * 1.9
			})
			idx += 1


func _animar_luzes_fogo() -> void:
	if _luzes_fogo.is_empty():
		return
	var t := Time.get_ticks_msec() * 0.005
	for item in _luzes_fogo:
		var luz: OmniLight3D = item["luz"]
		if is_instance_valid(luz):
			luz.light_energy = float(item["energia"]) * (0.91 + 0.09 * sin(t + float(item["fase"])) + 0.05 * sin(t * 2.4 + float(item["fase"])))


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


func _criar_flecha(origem: Vector3, direcao: Vector3, dano: int) -> void:
	var flecha := Area3D.new()
	flecha.set_script(FlechaScript)
	flecha.direcao = direcao
	flecha.dano = dano
	flecha.collision_layer = 8
	# Colide com cenário (layer 1) e inimigos (layer 4).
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
	_indice_monstro = (_indice_monstro + 1) % MONSTROS_CAP1.size()
	_mostrar_mensagem("Monstro derrotado (%d). Próximo adversário chegando..." % _derrotados)
	await get_tree().create_timer(1.8).timeout
	if get_tree().get_nodes_in_group("inimigos").size() > 0:
		return
	_instanciar_monstro(_indice_monstro)


func _trocar_monstro_treino(indice: int) -> void:
	_indice_monstro = clampi(indice, 0, MONSTROS_CAP1.size() - 1)
	for no in get_tree().get_nodes_in_group("inimigos"):
		no.queue_free()
	await get_tree().process_frame
	_instanciar_monstro(_indice_monstro)
	var atual := get_tree().get_first_node_in_group("inimigos")
	if atual != null:
		_mostrar_mensagem("Adversário de treino: %s" % atual.nome_monstro)


func _instanciar_monstro(indice: int) -> void:
	var cena: PackedScene = MONSTROS_CAP1[indice % MONSTROS_CAP1.size()]
	var novo := cena.instantiate()
	novo.name = "MonstroInimigo"
	add_child(novo)
	novo.global_position = _posicao_monstro
	novo.morreu.connect(_ao_monstro_morrer)


func _ao_dante_bloquear(perfeito: bool) -> void:
	if perfeito:
		_mostrar_mensagem("Defesa perfeita! Dante bloqueou e repeliu o ataque!")
	else:
		_mostrar_mensagem("Dante defendeu o ataque!")


func _ao_irmao_cair(nome: String) -> void:
	_mostrar_mensagem("%s caiu. Treino reiniciado." % nome)
	_reiniciar_posicoes()


func _reiniciar() -> void:
	_derrotados = 0
	_reiniciar_posicoes()
	_mostrar_mensagem("Treino reiniciado.")


func _reiniciar_posicoes() -> void:
	for irmao in [_dante, _kael]:
		irmao.restaurar(_posicoes_iniciais[irmao])
	for no in get_tree().get_nodes_in_group("inimigos"):
		no.queue_free()
	# Renasce um monstro limpo no próximo quadro.
	await get_tree().process_frame
	if get_tree().get_nodes_in_group("inimigos").is_empty():
		_instanciar_monstro(_indice_monstro)


func _mostrar_mensagem(texto: String) -> void:
	_mensagem = texto
	_mensagem_tempo = 3.5


func _atualizar_hud() -> void:
	# HUD decidido por Gustavo: sem barra nem número de vida. O retrato do
	# irmão ativo (sem fundo) machuca conforme a vida cai, e as bordas da
	# tela avermelham junto, pulsando quando ele está muito ferido.
	var fracao := clampf(float(_lider.vida) / float(maxi(_lider.vida_maxima, 1)), 0.0, 1.0)
	_retrato.definir(_lider.nome_personagem, fracao)
	_nome_ativo.text = _lider.nome_personagem
	var intensidade := clampf((0.66 - fracao) / 0.66, 0.0, 1.0)
	if fracao <= 0.33:
		intensidade *= 0.85 + 0.15 * sin(Time.get_ticks_msec() / 180.0)
	var material := _bordas.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("intensidade", intensidade)
	var texto := "Monstros derrotados: %d  |  1-5: trocar monstro  |  Esc: voltar a Valbrasa" % _derrotados
	if _mensagem_tempo > 0.0:
		texto += "\n" + _mensagem
	_rotulo_estado.text = texto
