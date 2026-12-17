extends Node
## Salvamento simples em JSON na pasta do usuário.
const CAMINHO := "user://treasure_hunt_save.json"

func salvar(dados: Dictionary) -> void:
    var arquivo := FileAccess.open(CAMINHO, FileAccess.WRITE)
    arquivo.store_string(JSON.stringify(dados))

func carregar() -> Dictionary:
    if not FileAccess.file_exists(CAMINHO):
        return {}
    var arquivo := FileAccess.open(CAMINHO, FileAccess.READ)
    var resultado = JSON.parse_string(arquivo.get_as_text())
    return resultado if resultado is Dictionary else {}
