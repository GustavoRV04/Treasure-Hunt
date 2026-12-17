extends Node3D
## Controlador da cena de treino de combate (cenas/cidades/combate_treino_3d.tscn).
## Tab troca o líder, o companheiro segue ao lado, a câmera acompanha o líder,
## R reinicia o treino. O lobo renasce sozinho para continuar testando.
## Regra do capítulo 1: combate apenas contra animais/monstros.

const FlechaScript := preload("res://scripts/sistemas/flecha.gd")
const LoboScene := preload("res://cenas/personagens/monstro_lobo.tscn")

var _lider: CharacterBody3D
var _companheiro: CharacterBody3D
var _derrotados: int = 0
var _mensagem: String = ""
var _mensagem_tempo: float = 0.0
var _posicao_monstro := Vector3(4.5, 0.1, -3.0)
var _posicoes_iniciais := {}

@onready var _dante: CharacterBody3D = $Dante
@onready var _kael: CharacterBody3D = $Kael
@onready var _camera: Camera3D = $Camera3D
@onready var _rotulo_estado: Label = $HUD/Estado
@onready var _retrato = $HUD/RetratoAtivo
@onready var _nome_ativo: Label = $HUD/NomeAtivo
@onready var _bordas = $HUD/BordasVermelhas


func _ready() -> void:
	_posicoes_iniciais[_dante] = _dante.global_position
	_posicoes_iniciais[_kael] = _kael.global_position
	_lider = _dante
	_companheiro = _kael
	_aplicar_papeis()
	for irmao in [_dante, _kael]:
		irmao.disparar_flecha.connect(_criar_flecha)
		irmao.caiu.connect(_ao_irmao_cair)
	var monstro := get_node_or_null("LoboInimigo")
	if monstro != null:
		_posicao_monstro = monstro.global_position
		monstro.morreu.connect(_ao_monstro_morrer)
	_mostrar_mensagem("Treino de combate: derrote o lobo. Ele renasce para testar de novo.")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var tecla := (event as InputEventKey).keycode
		if tecla == KEY_TAB:
			_trocar_lider()
			get_viewport().set_input_as_handled()
		elif tecla == KEY_R:
			_reiniciar()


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
	# Câmera alta de combate acompanhando o líder com suavidade.
	var alvo_camera := _lider.global_position + Vector3(0.0, 13.0, 9.5)
	_camera.global_position = _camera.global_position.lerp(alvo_camera, minf(delta * 5.0, 1.0))
	_camera.look_at(_lider.global_position + Vector3(0.0, 0.6, 0.0), Vector3.UP)
	_atualizar_hud()


func _trocar_lider() -> void:
	var anterior := _lider
	_lider = _companheiro
	_companheiro = anterior
	_aplicar_papeis()
	_mostrar_mensagem("Líder agora: %s" % _lider.nome_personagem)


func _aplicar_papeis() -> void:
	_lider.controlado = true
	_lider.deve_seguir = false
	_companheiro.controlado = false
	_companheiro.deve_seguir = true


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
	_mostrar_mensagem("Lobo derrotado (%d). Outro já vem aí..." % _derrotados)
	await get_tree().create_timer(2.0).timeout
	if get_tree().get_nodes_in_group("inimigos").size() > 0:
		return
	_instanciar_lobo()


func _instanciar_lobo() -> void:
	var novo := LoboScene.instantiate()
	novo.name = "LoboInimigo"
	add_child(novo)
	novo.global_position = _posicao_monstro
	novo.morreu.connect(_ao_monstro_morrer)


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
	# Renasce um lobo limpo no próximo quadro.
	await get_tree().process_frame
	if get_tree().get_nodes_in_group("inimigos").is_empty():
		_instanciar_lobo()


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
	var texto := "Lobos derrotados: %d" % _derrotados
	if _mensagem_tempo > 0.0:
		texto += "\n" + _mensagem
	_rotulo_estado.text = texto
