extends Node3D
## Portal interativo de cena (portas de prédios e portões de saída/entrada).
## Quando o líder se aproxima, exibe "[E] <texto_acao>" e troca de cena mantendo o líder ativo.

@export var texto_acao: String = "Entrar"
@export_file("*.tscn") var cena_destino: String = ""
@export var spawn_destino: String = ""
@export var raio_interacao: float = 2.4


func _ready() -> void:
	add_to_group("portais_cena")
