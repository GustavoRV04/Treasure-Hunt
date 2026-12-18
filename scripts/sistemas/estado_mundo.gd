class_name EstadoMundo
extends RefCounted
## Estado leve mantido em memória durante transições entre cenas (portas, portões e atividades).

static var spawn_destino: String = ""
static var lider_ativo: String = "Dante"
static var recorde_arco: int = 0
static var recorde_espada: int = 0
static var moedas_poco: int = 0
static var busca_brinquedos_ativa: bool = false
static var brinquedos_encontrados: Array[String] = []
static var atividades_visitadas: Dictionary = {}
