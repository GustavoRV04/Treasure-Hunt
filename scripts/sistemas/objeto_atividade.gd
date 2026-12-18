extends Node3D
## Ponto de atividade interativa em Valbrasa (quadro de avisos, treinos da academia,
## brinquedos escondidos do orfanato, poço dos desejos, inspeção das grades da prisão, etc.).

@export var id_atividade: String = ""
@export var tipo_atividade: String = "inspecao"
@export var texto_acao: String = "Examinar"
@export var raio_interacao: float = 2.7
@export var falas_dante: PackedStringArray = []
@export var falas_kael: PackedStringArray = []

var _pos_base: Vector3 = Vector3.ZERO


func _ready() -> void:
	_pos_base = position
	add_to_group("atividades_cidade")
	if tipo_atividade == "brinquedo_orfanato" and EstadoMundo.brinquedos_encontrados.has(id_atividade):
		visible = false


func esta_disponivel() -> bool:
	if tipo_atividade == "brinquedo_orfanato":
		return not EstadoMundo.brinquedos_encontrados.has(id_atividade)
	return true


func marcar_coletado() -> void:
	if id_atividade != "" and not EstadoMundo.brinquedos_encontrados.has(id_atividade):
		EstadoMundo.brinquedos_encontrados.append(id_atividade)
	visible = false


func obter_falas(nome_lider: String) -> Array:
	var origem := falas_kael if (nome_lider == "Kael" and not falas_kael.is_empty()) else falas_dante
	var lista: Array = []
	for linha in origem:
		var idx := linha.find(":")
		if idx > 0:
			lista.append({
				"nome": linha.substr(0, idx).strip_edges(),
				"texto": linha.substr(idx + 1).strip_edges()
			})
		else:
			lista.append({"nome": texto_acao, "texto": linha})
	return lista


func _process(_delta: float) -> void:
	if tipo_atividade == "brinquedo_orfanato" and visible:
		var t := Time.get_ticks_msec() * 0.004
		position.y = _pos_base.y + 0.08 * sin(t)
		rotation.y += 0.018
