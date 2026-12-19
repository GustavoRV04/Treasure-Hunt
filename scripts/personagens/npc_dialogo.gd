extends StaticBody3D
## NPC interativo de exploração (Capítulo 1).
## Suporta arquivos .dialogue do Dialogue Manager em dados/dialogos/ (padrão para falas novas),
## mantendo compatibilidade com JSON legado e falas_padrao.

@export var nome_npc: String = "Morador"
@export var arquivo_dialogo: String = ""
@export var titulo_dialogo: String = "start"
@export var falas_padrao: PackedStringArray = []


func _ready() -> void:
	add_to_group("npcs_falantes")


func usa_dialogue_manager() -> bool:
	return arquivo_dialogo.ends_with(".dialogue") and ResourceLoader.exists(arquivo_dialogo)


func obter_falas() -> Array:
	if arquivo_dialogo != "" and not arquivo_dialogo.ends_with(".dialogue") and FileAccess.file_exists(arquivo_dialogo):
		var arq := FileAccess.open(arquivo_dialogo, FileAccess.READ)
		if arq != null:
			var parsed = JSON.parse_string(arq.get_as_text())
			if parsed is Array and not parsed.is_empty():
				return parsed
	var lista: Array = []
	for linha in falas_padrao:
		var idx := linha.find(":")
		if idx > 0:
			lista.append({
				"nome": linha.substr(0, idx).strip_edges(),
				"texto": linha.substr(idx + 1).strip_edges()
			})
		else:
			lista.append({"nome": nome_npc, "texto": linha})
	return lista
