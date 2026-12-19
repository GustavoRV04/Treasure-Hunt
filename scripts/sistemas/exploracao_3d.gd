extends Node3D
## Controlador de exploração HD-2D (Valbrasa e interiores pacíficos).
## Câmera baixa/frontal em perspectiva estilo Octopath Traveler, com oscilação
## nas luzes de fogo/lanternas, títulos dinâmicos por distrito, diálogos com NPCs
## e atividades jogáveis dentro da cidade (treino de espada, desafio de arco,
## busca de brinquedos no bairro residencial, quadro de avisos, poço e inspeções).

const FlechaScript := preload("res://scripts/sistemas/flecha.gd")
const OclusaoCameraScript := preload("res://scripts/sistemas/oclusao_camera.gd")

@export var nome_area: String = "Valbrasa — Praça Central"
@export var usar_distritos_valbrasa: bool = true
@export var deslocamento_camera := Vector3(0.0, 7.2, 14.2)
@export var altura_foco: float = 0.95
@export var suavidade_camera: float = 5.5
@export var limite_camera_x := Vector2(-68.0, 68.0)
@export var limite_camera_z := Vector2(-58.0, 46.0)

var _lider: CharacterBody3D
var _companheiro: CharacterBody3D
var _luzes_fogo: Array[Dictionary] = []
var _npc_proximo: Node3D = null
var _portal_proximo: Node3D = null
var _atividade_proxima: Node3D = null
var _em_dialogo: bool = false
var _em_dialogo_plugin: bool = false
var _falas_atuais: Array = []
var _indice_fala: int = 0
var _trocando_cena: bool = false

# Estado de atividades jogáveis na Academia e na cidade
var _treino_ativo: String = "" # "", "espada", "arco"
var _treino_pontos: int = 0
var _treino_tempo: float = 0.0
var _treino_origem: Vector3 = Vector3.ZERO
var _indice_alvo_destaque: int = 0
var _alvos_espada: Array[Node3D] = []
var _alvos_arco: Array[Node3D] = []
var _aviso_banner_tempo: float = 0.0
var _aviso_banner_texto: String = ""
var _quadro_indice: int = 0
var _oclusao: Node = null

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
var _rotulo_atividade: Label = null


func _ready() -> void:
	for irmao in [_dante, _kael]:
		irmao.modo_exploracao = true
		if irmao.has_signal("disparar_flecha"):
			irmao.disparar_flecha.connect(_criar_flecha)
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
		_painel_dialogo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_painel_dialogo.focus_mode = Control.FOCUS_NONE
	if _aviso_interacao != null:
		_aviso_interacao.visible = false
	get_viewport().gui_release_focus()
	_garantir_hud_atividade()
	_registrar_alvos_treino()
	_conectar_dialogue_manager()
	_posicionar_camera_imediato()
	_registrar_luzes_fogo()
	_oclusao = OclusaoCameraScript.new()
	add_child(_oclusao)
	_oclusao.preparar(self)


func _conectar_dialogue_manager() -> void:
	var dm := get_node_or_null("/root/DialogueManager")
	if dm == null:
		return
	if dm.has_signal("dialogue_started") and not dm.dialogue_started.is_connected(_ao_dialogo_plugin_iniciar):
		dm.dialogue_started.connect(_ao_dialogo_plugin_iniciar)
	if dm.has_signal("dialogue_ended") and not dm.dialogue_ended.is_connected(_ao_dialogo_plugin_encerrar):
		dm.dialogue_ended.connect(_ao_dialogo_plugin_encerrar)


func _ao_dialogo_plugin_iniciar(_resource = null) -> void:
	_em_dialogo = true
	_em_dialogo_plugin = true
	if _aviso_interacao != null:
		_aviso_interacao.visible = false
	_aplicar_papeis()
	_dante.velocity = Vector3.ZERO
	_kael.velocity = Vector3.ZERO


func _ao_dialogo_plugin_encerrar(_resource = null) -> void:
	_em_dialogo = false
	_em_dialogo_plugin = false
	_aplicar_papeis()
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()


func _garantir_hud_atividade() -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	_rotulo_atividade = hud.get_node_or_null("BannerAtividade") as Label
	if _rotulo_atividade == null:
		_rotulo_atividade = Label.new()
		_rotulo_atividade.name = "BannerAtividade"
		_rotulo_atividade.offset_left = 20.0
		_rotulo_atividade.offset_top = 86.0
		_rotulo_atividade.offset_right = 880.0
		_rotulo_atividade.offset_bottom = 122.0
		_rotulo_atividade.add_theme_color_override("font_color", Color(1.0, 0.9, 0.58, 1.0))
		_rotulo_atividade.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
		_rotulo_atividade.add_theme_constant_override("shadow_offset_x", 2)
		_rotulo_atividade.add_theme_constant_override("shadow_offset_y", 2)
		_rotulo_atividade.add_theme_font_size_override("font_size", 19)
		_rotulo_atividade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rotulo_atividade.visible = false
		hud.add_child(_rotulo_atividade)


func _registrar_alvos_treino() -> void:
	_alvos_espada.clear()
	_alvos_arco.clear()
	for no in get_tree().get_nodes_in_group("alvos_treino"):
		var alvo := no as Node3D
		if alvo == null:
			continue
		if alvo.has_signal("acertado"):
			alvo.acertado.connect(_ao_acertar_alvo)
		if String(alvo.get("tipo_alvo")) == "arco":
			_alvos_arco.append(alvo)
		else:
			_alvos_espada.append(alvo)


func _input(event: InputEvent) -> void:
	# Trata Tab em _input (antes do sistema de foco GUI ui_focus_next) para nunca ser engolido após trocar de cena.
	if _trocando_cena or _em_dialogo:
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
	if _em_dialogo_plugin:
		return
	if _em_dialogo:
		if tecla == KEY_E or tecla == KEY_ENTER or tecla == KEY_KP_ENTER or tecla == KEY_SPACE:
			_avancar_dialogo()
			get_viewport().set_input_as_handled()
		elif tecla == KEY_ESCAPE:
			_encerrar_dialogo()
			get_viewport().set_input_as_handled()
		return
	if _treino_ativo != "" and tecla == KEY_ESCAPE:
		_encerrar_treino(true)
		get_viewport().set_input_as_handled()
		return
	if tecla == KEY_E or tecla == KEY_ENTER or tecla == KEY_KP_ENTER:
		if _treino_ativo != "":
			_encerrar_treino(true)
			get_viewport().set_input_as_handled()
			return
		var alvo_tipo := _melhor_interacao()
		if alvo_tipo == "portal" and _portal_proximo != null:
			get_viewport().set_input_as_handled()
			_ativar_portal(_portal_proximo)
		elif alvo_tipo == "atividade" and _atividade_proxima != null:
			get_viewport().set_input_as_handled()
			_executar_atividade(_atividade_proxima)
		elif alvo_tipo == "npc" and _npc_proximo != null:
			get_viewport().set_input_as_handled()
			_iniciar_dialogo(_npc_proximo)


func _melhor_interacao() -> String:
	var best_tipo := ""
	var best_dist := INF
	if _portal_proximo != null:
		var dp := _lider.global_position.distance_to(_portal_proximo.global_position)
		if dp < best_dist:
			best_dist = dp
			best_tipo = "portal"
	if _atividade_proxima != null:
		var da := _lider.global_position.distance_to(_atividade_proxima.global_position)
		if da < best_dist:
			best_dist = da
			best_tipo = "atividade"
	if _npc_proximo != null:
		var dn := _lider.global_position.distance_to(_npc_proximo.global_position)
		if dn < best_dist:
			best_dist = dn
			best_tipo = "npc"
	return best_tipo


func _process(delta: float) -> void:
	_aviso_banner_tempo = maxf(_aviso_banner_tempo - delta, 0.0)
	if not _em_dialogo:
		_atualizar_companheiro()
		_atualizar_proximos()
		_atualizar_treino(delta)
	_atualizar_camera(delta)
	if _oclusao != null:
		_oclusao.atualizar(delta, _camera, _lider, _companheiro)
	_animar_luzes_fogo()
	_atualizar_distrito()
	_atualizar_hud()


func _trocar_lider() -> void:
	if _treino_ativo != "":
		_encerrar_treino(true)
	var anterior := _lider
	_lider = _companheiro
	_companheiro = anterior
	EstadoMundo.lider_ativo = _lider.nome_personagem
	_aplicar_papeis()


func _aplicar_papeis() -> void:
	var em_treino := _treino_ativo != ""
	_dante.modo_exploracao = not em_treino
	_kael.modo_exploracao = not em_treino
	_dante.em_dialogo = _em_dialogo
	_kael.em_dialogo = _em_dialogo
	_lider.controlado = not _em_dialogo
	_lider.deve_seguir = false
	_lider.lider_referencia = null
	_companheiro.controlado = false
	_companheiro.deve_seguir = not _em_dialogo
	_companheiro.lider_referencia = _lider


func _atualizar_companheiro() -> void:
	_companheiro.lider_referencia = _lider
	var olhar: Vector3 = _lider.direcao_olhar
	var lado := Vector3(-olhar.z, 0.0, olhar.x)
	var sinal := 1.0
	if (_companheiro.global_position - _lider.global_position).dot(lado) < 0.0:
		sinal = -1.0
	_companheiro.posicao_alvo_companheiro = _lider.global_position + lado * sinal * 1.15 - olhar * 0.30


func _atualizar_proximos() -> void:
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

	var melhor_atv: Node3D = null
	var melhor_dist_atv := INF
	for no in get_tree().get_nodes_in_group("atividades_cidade"):
		var atv := no as Node3D
		if atv == null:
			continue
		if atv.has_method("esta_disponivel") and not atv.esta_disponivel():
			continue
		var raio: float = float(atv.get("raio_interacao"))
		var d := _lider.global_position.distance_to(atv.global_position)
		if d <= raio and d < melhor_dist_atv:
			melhor_atv = atv
			melhor_dist_atv = d
	_atividade_proxima = melhor_atv

	if _aviso_interacao != null:
		if _em_dialogo:
			_aviso_interacao.visible = false
		elif _treino_ativo != "":
			_aviso_interacao.text = "[E] ou [ESC] Encerrar treino da Academia"
			_aviso_interacao.visible = true
		else:
			var tipo := _melhor_interacao()
			if tipo == "portal" and _portal_proximo != null:
				_aviso_interacao.text = "[E] %s" % String(_portal_proximo.get("texto_acao"))
				_aviso_interacao.visible = true
			elif tipo == "atividade" and _atividade_proxima != null:
				_aviso_interacao.text = "[E] %s" % String(_atividade_proxima.get("texto_acao"))
				_aviso_interacao.visible = true
			elif tipo == "npc" and _npc_proximo != null:
				_aviso_interacao.text = "[E] Conversar com %s" % String(_npc_proximo.get("nome_npc"))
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


func _executar_atividade(atv: Node3D) -> void:
	var tipo := String(atv.get("tipo_atividade"))
	var id_atv := String(atv.get("id_atividade"))
	if id_atv != "":
		EstadoMundo.atividades_visitadas[id_atv] = true

	if tipo == "treino_espada":
		_iniciar_treino("espada", atv.global_position)
		return
	elif tipo == "treino_arco":
		_iniciar_treino("arco", atv.global_position)
		return
	elif tipo == "brinquedo_orfanato":
		EstadoMundo.busca_brinquedos_ativa = true
		if atv.has_method("marcar_coletado"):
			atv.marcar_coletado()
		var total := EstadoMundo.brinquedos_encontrados.size()
		_mostrar_banner("Brinquedo do Orfanato encontrado! (%d/3)" % total, 4.5)
		if total >= 3:
			_iniciar_falas([
				{"nome": "Kael", "texto": "Achamos os três! As crianças do Lar do Amanhecer vão ficar felizes."},
				{"nome": "Dante", "texto": "Vamos avisar a pequena Sofia perto do orfanato quando passarmos por lá."}
			])
		else:
			_iniciar_falas([
				{"nome": _lider.nome_personagem, "texto": "Achei um dos piões de madeira que as crianças esconderam pelo bairro! (%d/3)" % total}
			])
		return
	elif tipo == "poco_desejos":
		EstadoMundo.moedas_poco += 1
		_mostrar_banner("Moeda lançada no Poço Central de Valbrasa (%d)" % EstadoMundo.moedas_poco, 3.8)
		if _lider == _dante:
			_iniciar_falas([
				{"nome": "Dante", "texto": "Mais uma moeda... Só peço que o Lar do Amanhecer continue em paz."},
				{"nome": "Kael", "texto": "Você sempre faz pedido sério demais, Dante. Eu pediria uma espada nova ou um arco élfico."}
			])
		else:
			_iniciar_falas([
				{"nome": "Kael", "texto": "Lá vai! Um dia a gente sai destas muralhas e conhece o resto de Umbralis."},
				{"nome": "Dante", "texto": "Primeiro vamos sobreviver ao treino da Academia sem o instrutor arrancar nossa cabeça."}
			])
		return
	elif tipo == "quadro_avisos":
		var avisos := [
			[
				{"nome": "Edital 1/3 — Decreto da Cidadela", "texto": "Por ordem do Ancião Orsino: o acesso à Cidadela Alta permanece sob vigilância redobrada. Aproximar-se do Calabouço sem autorização é crime."},
				{"nome": "Dante", "texto": "As rondas aumentaram muito desde a semana passada..."}
			],
			[
				{"nome": "Edital 2/3 — Contrato da Trilha Sul", "texto": "Atenção, mercenários e recrutas: matilhas de lobos, aranhas gigantes e slimes avançaram sobre o Acampamento Abandonado ao sul do portão."},
				{"nome": "Kael", "texto": "Perfeito! É lá fora que a gente mostra serviço de verdade."}
			],
			[
				{"nome": "Edital 3/3 — Academia de Mercenários", "texto": "Campo leste aberto para treino diário de espada e arco. Recrutas que quebrarem recordes nos alvos ganham destaque nas patrulhas externas."}
			]
		]
		var escolha: Array = avisos[_quadro_indice % avisos.size()]
		_quadro_indice += 1
		_iniciar_falas(escolha)
		return
	elif tipo == "sino_academia":
		_mostrar_banner("BONG! O sino de treino ecoa por todo o pátio da Academia!", 3.6)
		_iniciar_falas([
			{"nome": "Instrutor da Academia", "texto": "Ei! Se tocou o sino, é porque quer treinar! Escolha a arena de espadas ou a linha de arco!"}
		])
		return
	elif tipo == "quadro_guilda":
		if _abrir_dialogue_manager("res://dados/dialogos/guilda_valbrasa.dialogue", "quadro_missoes"):
			return
	elif tipo == "placa_caravanas":
		if _abrir_dialogue_manager("res://dados/dialogos/sudoeste_valbrasa.dialogue", "placa_caravanas"):
			return
	elif tipo == "terreno_guilda":
		_iniciar_falas([
			{"nome": "Placa da Obra — Guilda dos Mercenários", "texto": "Terreno reservado para a Sede da Guilda dos Mercenários de Valbrasa. Em breve: quadro oficial de missões, contratos de caça e recompensas."},
			{"nome": "Kael", "texto": "Finalmente um lugar só para pegar contratos de verdade, separado dos treinos da Academia!"},
			{"nome": "Dante", "texto": "E fica bem ao lado do alojamento e das barracas de suprimentos. Vai ser movimentado quando abrir."}
		])
		return
	elif tipo == "capela_sol":
		_mostrar_banner("Um toque suave do sino da Capela do Sol ecoa sobre Valbrasa...", 3.8)
		if _lider == _dante:
			_iniciar_falas([
				{"nome": "Dante", "texto": "O vitral do Sol brilha mais forte aqui do que em qualquer outro lugar da cidade..."},
				{"nome": "Kael", "texto": "As preces agradecem pelo sol ter voltado a Umbralis. Só queria saber por que quase ninguém comenta como isso aconteceu."}
			])
		else:
			_iniciar_falas([
				{"nome": "Kael", "texto": "Dizem que a Capela foi erguida logo depois da grande guerra, quando o sol voltou a nascer forte sobre Valbrasa."},
				{"nome": "Dante", "texto": "Vamos respeitar o silêncio daqui, Kael. A Irmã Solange está observando."}
			])
		return

	if atv.has_method("obter_falas"):
		var falas: Array = atv.obter_falas(_lider.nome_personagem)
		if not falas.is_empty():
			_iniciar_falas(falas)


func _iniciar_treino(tipo: String, origem: Vector3) -> void:
	_treino_ativo = tipo
	_treino_pontos = 0
	_treino_tempo = 25.0
	_treino_origem = origem
	if tipo == "espada":
		_lider = _dante
		_companheiro = _kael
		EstadoMundo.lider_ativo = "Dante"
		for alvo in _alvos_espada:
			if alvo.has_method("definir_treino"):
				alvo.definir_treino(true, true)
		for alvo in _alvos_arco:
			if alvo.has_method("definir_treino"):
				alvo.definir_treino(false, false)
		_mostrar_banner("TREINO DE ESPADA: Botão Esquerdo golpeia bonecos | Botão Direito testa defesa!", 4.5)
	else:
		_lider = _kael
		_companheiro = _dante
		EstadoMundo.lider_ativo = "Kael"
		_indice_alvo_destaque = 0
		for alvo in _alvos_espada:
			if alvo.has_method("definir_treino"):
				alvo.definir_treino(false, false)
		_atualizar_destaque_arco()
		_mostrar_banner("DESAFIO DE ARCO: Mire com o mouse e clique Botão Esquerdo! Alvo dourado vale +2!", 4.5)
	_aplicar_papeis()


func _atualizar_destaque_arco() -> void:
	for i in range(_alvos_arco.size()):
		var alvo := _alvos_arco[i]
		if alvo.has_method("definir_treino"):
			alvo.definir_treino(true, i == _indice_alvo_destaque)


func _ao_acertar_alvo(alvo: Node3D) -> void:
	if _treino_ativo == "":
		return
	var eh_ouro := bool(alvo.get("destacado"))
	if _treino_ativo == "arco":
		var ganho := 2 if eh_ouro else 1
		_treino_pontos += ganho
		if _alvos_arco.size() > 1 and eh_ouro:
			_indice_alvo_destaque = (_indice_alvo_destaque + 1) % _alvos_arco.size()
			_atualizar_destaque_arco()
		_mostrar_banner("Na mosca! +%d pts (Total: %d)" % [ganho, _treino_pontos], 1.4)
	elif _treino_ativo == "espada":
		_treino_pontos += 1
		_mostrar_banner("Golpe firme! Combo de treino: %d" % _treino_pontos, 1.3)


func _atualizar_treino(delta: float) -> void:
	if _treino_ativo == "":
		return
	_treino_tempo -= delta
	if _lider.global_position.distance_to(_treino_origem) > 20.0:
		_encerrar_treino(true)
		return
	if _treino_tempo <= 0.0:
		_encerrar_treino(false)


func _encerrar_treino(cancelado: bool) -> void:
	var tipo := _treino_ativo
	var pts := _treino_pontos
	_treino_ativo = ""
	for alvo in _alvos_espada:
		if alvo.has_method("definir_treino"):
			alvo.definir_treino(false, false)
	for alvo in _alvos_arco:
		if alvo.has_method("definir_treino"):
			alvo.definir_treino(false, false)
	_aplicar_papeis()
	if cancelado:
		_mostrar_banner("Treino encerrado (%d pts)." % pts, 3.0)
		return
	if tipo == "arco":
		var novo_rec := pts > EstadoMundo.recorde_arco
		if novo_rec:
			EstadoMundo.recorde_arco = pts
		var posto := "Atirador de Valbrasa" if pts >= 14 else ("Arqueiro Firme" if pts >= 8 else "Recruta em Formação")
		_iniciar_falas([
			{"nome": "Instrutor de Arco", "texto": "Fim de tempo! Você marcou %d pontos — classificação: %s! (Recorde: %d)" % [pts, posto, EstadoMundo.recorde_arco]},
			{"nome": "Kael", "texto": "Da próxima vez eu acerto ainda mais rápido!"}
		])
	elif tipo == "espada":
		var novo_rec := pts > EstadoMundo.recorde_espada
		if novo_rec:
			EstadoMundo.recorde_espada = pts
		var posto := "Lâmina de Aço" if pts >= 14 else ("Espadachim Constante" if pts >= 8 else "Aquecimento Feito")
		_iniciar_falas([
			{"nome": "Instrutor da Arena", "texto": "Boa sequência, Dante! %d golpes firmes — %s! (Recorde: %d)" % [pts, posto, EstadoMundo.recorde_espada]},
			{"nome": "Dante", "texto": "A guarda está mais firme. Só espero não precisar usar isso dentro das muralhas."}
		])


func _criar_flecha(origem: Vector3, direcao: Vector3, dano: int) -> void:
	var flecha := Area3D.new()
	flecha.set_script(FlechaScript)
	flecha.direcao = direcao
	flecha.dano = dano
	flecha.collision_layer = 8
	flecha.collision_mask = 5
	var colisao := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 0.28
	colisao.shape = esfera
	flecha.add_child(colisao)
	var malha := MeshInstance3D.new()
	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.06, 0.06, 0.72)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.85, 0.55)
	material.emission_enabled = true
	material.emission = Color(0.65, 0.52, 0.2)
	caixa.material = material
	malha.mesh = caixa
	flecha.add_child(malha)
	add_child(flecha)
	flecha.global_position = origem
	if direcao.length_squared() > 0.001:
		flecha.look_at(origem + direcao, Vector3.UP)


func _mostrar_banner(texto: String, duracao: float = 3.5) -> void:
	_aviso_banner_texto = texto
	_aviso_banner_tempo = duracao


func _abrir_dialogue_manager(caminho: String, titulo: String = "start") -> bool:
	var dm := get_node_or_null("/root/DialogueManager")
	if dm == null or caminho == "" or not ResourceLoader.exists(caminho):
		return false
	var res := load(caminho)
	if res == null:
		return false
	_em_dialogo = true
	_em_dialogo_plugin = true
	_aplicar_papeis()
	_dante.velocity = Vector3.ZERO
	_kael.velocity = Vector3.ZERO
	if _aviso_interacao != null:
		_aviso_interacao.visible = false
	dm.show_dialogue_balloon(res, titulo)
	return true


func _iniciar_dialogo(npc: Node3D) -> void:
	if npc.has_method("usa_dialogue_manager") and npc.usa_dialogue_manager():
		var caminho_dm := String(npc.get("arquivo_dialogo"))
		var titulo_dm := String(npc.get("titulo_dialogo"))
		if titulo_dm == "":
			titulo_dm = "start"
		if _abrir_dialogue_manager(caminho_dm, titulo_dm):
			return
	if npc.name == "CriancaEsconde":
		EstadoMundo.busca_brinquedos_ativa = true
		var achados := EstadoMundo.brinquedos_encontrados.size()
		if achados >= 3:
			_iniciar_falas([
				{"nome": "Sofia (Lar do Amanhecer)", "texto": "Vocês acharam os três piões escondidos pelo bairro! Sabia que ninguém ganha dos irmãos Dante e Kael!"},
				{"nome": "Kael", "texto": "Da próxima esconde mais difícil, baixinha!"}
			])
			return
		elif achados > 0:
			_iniciar_falas([
				{"nome": "Sofia (Lar do Amanhecer)", "texto": "Já acharam %d de 3 piões de madeira! Procurem perto dos quintais, cercas e bancos do bairro residencial!" % achados}
			])
			return
	if not npc.has_method("obter_falas"):
		return
	var falas: Array = npc.obter_falas()
	if falas.is_empty():
		return
	_iniciar_falas(falas)


func _iniciar_falas(falas: Array) -> void:
	_falas_atuais = falas
	_indice_fala = 0
	_em_dialogo = true
	_dante.em_dialogo = true
	_kael.em_dialogo = true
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
	if pos.y >= 4.4:
		if pos.x >= 17.0:
			novo_titulo = "Valbrasa — Cidadela Alta: Prisão dos Pálidos (Calabouço)"
		elif pos.x <= -19.0:
			novo_titulo = "Valbrasa — Cidadela Alta: Quartel Militar"
		else:
			novo_titulo = "Valbrasa — Cidadela Alta: Mansão do Ancião Orsino"
	elif pos.z <= -20.5 and pos.y >= 2.15:
		novo_titulo = "Valbrasa — Escadaria Real da Cidadela"
	elif pos.x >= 32.0 and pos.z >= 10.0:
		novo_titulo = "Valbrasa — Academia de Mercenários"
	elif pos.x >= 32.0:
		novo_titulo = "Valbrasa — Largo da Guilda dos Mercenários"
	elif pos.z >= 20.5 and pos.x <= -24.5:
		novo_titulo = "Valbrasa — Pátio das Caravanas e Hortas do Poente"
	elif pos.z >= 21.5:
		novo_titulo = "Valbrasa — Portão Sul e Avenida dos Viajantes"
	elif pos.x <= -22.5:
		if pos.x <= -46.5 and pos.z <= 2.5:
			novo_titulo = "Valbrasa — Orfanato Lar do Amanhecer"
		elif pos.x >= -44.5 and pos.x <= -24.5 and pos.z <= 2.5:
			novo_titulo = "Valbrasa — Capela do Sol"
		else:
			novo_titulo = "Valbrasa — Bairro Residencial"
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
	if _rotulo_atividade != null:
		if _treino_ativo == "espada":
			_rotulo_atividade.text = "Treino de Espada (Dante) — Golpes: %d   Tempo: %.1fs   (Botão Esq: atacar | Dir: defender | ESC: sair)" % [_treino_pontos, maxf(_treino_tempo, 0.0)]
			_rotulo_atividade.visible = true
		elif _treino_ativo == "arco":
			_rotulo_atividade.text = "Desafio de Arco (Kael) — Pontos: %d   Tempo: %.1fs   Recorde: %d   (Mouse + Botão Esq | ESC: sair)" % [_treino_pontos, maxf(_treino_tempo, 0.0), EstadoMundo.recorde_arco]
			_rotulo_atividade.visible = true
		elif _aviso_banner_tempo > 0.0:
			_rotulo_atividade.text = _aviso_banner_texto
			_rotulo_atividade.visible = true
		elif EstadoMundo.busca_brinquedos_ativa and EstadoMundo.brinquedos_encontrados.size() < 3 and usar_distritos_valbrasa:
			_rotulo_atividade.text = "Atividade no Bairro Residencial: Piões escondidos (%d/3)" % EstadoMundo.brinquedos_encontrados.size()
			_rotulo_atividade.visible = true
		else:
			_rotulo_atividade.visible = false
