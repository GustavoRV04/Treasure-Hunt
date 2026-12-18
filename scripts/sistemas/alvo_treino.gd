extends StaticBody3D
## Alvo interativo da Academia de Mercenários (boneco de espada ou alvo de arco).
## Entra no grupo "inimigos" apenas durante o treino ativo para responder aos golpes
## do Dante e às flechas do Kael, com recuo físico e brilho de destaque.

signal acertado(alvo: Node3D)

@export var tipo_alvo: String = "espada" # "espada" ou "arco"
@export var nome_alvo: String = "Boneco de Treino"

var destacado: bool = false
var _ativo: bool = false
var _recuo_tempo: float = 0.0
var _recuo_eixo: Vector3 = Vector3(1.0, 0.0, 0.0)
var _rot_base: Vector3 = Vector3.ZERO
var _luz_destaque: OmniLight3D = null
var _anel_destaque: MeshInstance3D = null
var _anel_material: StandardMaterial3D = null


func _ready() -> void:
	_rot_base = rotation
	add_to_group("alvos_treino")
	_criar_indicador_destaque()


func _criar_indicador_destaque() -> void:
	_luz_destaque = OmniLight3D.new()
	_luz_destaque.name = "LuzDestaque"
	_luz_destaque.position = Vector3(0.0, 1.55, 0.35)
	_luz_destaque.light_color = Color(1.0, 0.84, 0.32)
	_luz_destaque.light_energy = 2.8
	_luz_destaque.omni_range = 4.2
	_luz_destaque.visible = false
	add_child(_luz_destaque)

	_anel_destaque = MeshInstance3D.new()
	_anel_destaque.name = "AnelDestaque"
	_anel_destaque.position = Vector3(0.0, 0.08, 0.0)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.68
	_anel_material = StandardMaterial3D.new()
	_anel_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_anel_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_anel_material.albedo_color = Color(1.0, 0.82, 0.28, 0.72)
	torus.material = _anel_material
	_anel_destaque.mesh = torus
	_anel_destaque.visible = false
	add_child(_anel_destaque)


func definir_treino(ativo: bool, eh_destacado: bool = false) -> void:
	_ativo = ativo
	destacado = eh_destacado
	if _ativo:
		if not is_in_group("inimigos"):
			add_to_group("inimigos")
	else:
		if is_in_group("inimigos"):
			remove_from_group("inimigos")
	if _luz_destaque != null:
		_luz_destaque.visible = _ativo and destacado
	if _anel_destaque != null:
		_anel_destaque.visible = _ativo
		if _anel_material != null:
			if destacado:
				_anel_material.albedo_color = Color(1.0, 0.82, 0.25, 0.82)
			else:
				_anel_material.albedo_color = Color(0.55, 0.82, 0.96, 0.36)


func receber_dano(_valor: int, origem: Vector3) -> void:
	if not _ativo:
		return
	_recuo_tempo = 0.34
	var diff := global_position - origem
	diff.y = 0.0
	if diff.length_squared() > 0.01:
		diff = diff.normalized()
		_recuo_eixo = Vector3(diff.z, 0.0, -diff.x).normalized()
	else:
		_recuo_eixo = Vector3(1.0, 0.0, 0.0)
	acertado.emit(self)


func _process(delta: float) -> void:
	if _recuo_tempo > 0.0:
		_recuo_tempo = maxf(_recuo_tempo - delta, 0.0)
		var prog := _recuo_tempo / 0.34
		var incl := sin(prog * PI * 2.5) * prog * 0.28
		rotation = _rot_base + Vector3(_recuo_eixo.x * incl, 0.0, _recuo_eixo.z * incl)
		if _luz_destaque != null:
			_luz_destaque.visible = true
			_luz_destaque.light_energy = 4.6
	else:
		rotation = _rot_base
		if _luz_destaque != null:
			_luz_destaque.visible = _ativo and destacado
			_luz_destaque.light_energy = 2.6 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
