class_name OclusaoCamera
extends Node
## Controlador universal de recorte circular HD-2D quando construções, muros ou árvores
## ficam entre a câmera e Dante/Kael.
## Preserva toda a arquitetura da cena: apenas abre uma janela circular suave (dither Bayer 4x4)
## exatamente ao redor dos personagens encobertos e restaura os materiais originais ao sair.

const RecorteShader := preload("res://scripts/shaders/recorte_oclusao.gdshader")

var _estruturas: Array[Dictionary] = []
var _sprites_frente: Array[Dictionary] = []
var _inicializado: bool = false


func preparar(raiz_cena: Node3D) -> void:
	_estruturas.clear()
	_sprites_frente.clear()
	_inicializado = false
	if raiz_cena == null:
		return

	# Registra cada construção, torre, muro ou complexo como unidade independente de recorte
	var grupos_estruturas := ["Construcoes", "MuralhasEPortoes", "ComplexoAcademia", "AtividadesCidade", "Cenario", "Acampamento"]
	for nome_grupo in grupos_estruturas:
		var cont := raiz_cena.get_node_or_null(nome_grupo)
		if cont == null:
			continue
		for filho in cont.get_children():
			if filho is Node3D:
				_registrar_estrutura(filho as Node3D)

	# Também registra árvores/folhagens altas para ficarem translúcidas se cobrirem os irmãos
	var natureza := raiz_cena.get_node_or_null("NaturezaEDetalhes")
	if natureza != null:
		for filho in natureza.get_children():
			if filho is Sprite3D:
				var sp := filho as Sprite3D
				var aabb := _aabb_global_visual(sp)
				if aabb.size.y >= 1.7:
					_sprites_frente.append({
						"sprite": sp,
						"aabb": aabb,
						"alpha_base": sp.modulate.a,
						"alpha_atual": sp.modulate.a,
						"alpha_cut_orig": sp.alpha_cut,
					})
	_inicializado = true


func _registrar_estrutura(no_raiz: Node3D) -> void:
	var malhas: Array[Dictionary] = []
	var sprites: Array[Dictionary] = []
	var aabb_total := AABB()
	var tem_aabb := false

	var pilha: Array[Node] = [no_raiz]
	while not pilha.is_empty():
		var atual: Node = pilha.pop_back()
		if atual is MeshInstance3D:
			var mi := atual as MeshInstance3D
			if mi.mesh != null and mi.name != "Anel":
				var aabb_g := _aabb_global_visual(mi)
				if aabb_g.size.length_squared() > 0.01:
					if not tem_aabb:
						aabb_total = aabb_g
						tem_aabb = true
					else:
						aabb_total = aabb_total.merge(aabb_g)
				var mat_orig := _obter_material_malha(mi)
				malhas.append({
					"mesh_node": mi,
					"override_orig": mi.material_override,
					"mat_base": mat_orig,
					"shader_mat": null,
				})
		elif atual is Sprite3D:
			var sp := atual as Sprite3D
			var aabb_s := _aabb_global_visual(sp)
			if aabb_s.size.length_squared() > 0.01:
				if not tem_aabb:
					aabb_total = aabb_s
					tem_aabb = true
				else:
					aabb_total = aabb_total.merge(aabb_s)
			sprites.append({
				"sprite": sp,
				"alpha_base": sp.modulate.a,
				"alpha_cut_orig": sp.alpha_cut,
			})
		for c in atual.get_children():
			pilha.append(c)

	# Só registra estruturas altas o suficiente para realmente esconder um personagem (> 1.35m)
	if tem_aabb and aabb_total.size.y >= 1.35 and (not malhas.is_empty() or not sprites.is_empty()):
		_estruturas.append({
			"node": no_raiz,
			"aabb": aabb_total.grow(0.25),
			"malhas": malhas,
			"sprites": sprites,
			"forca": 0.0,
			"ativo": false,
		})


func _aabb_global_visual(vis: VisualInstance3D) -> AABB:
	var local_aabb := vis.get_aabb()
	if local_aabb.size.length_squared() < 0.0001:
		return AABB()
	var xf := vis.global_transform
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for i in range(8):
		var c := xf * local_aabb.get_endpoint(i)
		min_v.x = minf(min_v.x, c.x)
		min_v.y = minf(min_v.y, c.y)
		min_v.z = minf(min_v.z, c.z)
		max_v.x = maxf(max_v.x, c.x)
		max_v.y = maxf(max_v.y, c.y)
		max_v.z = maxf(max_v.z, c.z)
	return AABB(min_v, max_v - min_v)


func _obter_material_malha(mi: MeshInstance3D) -> Material:
	if mi.material_override != null:
		return mi.material_override
	if mi.get_surface_override_material_count() > 0 and mi.get_surface_override_material(0) != null:
		return mi.get_surface_override_material(0)
	if mi.mesh != null and mi.mesh.get_surface_count() > 0:
		return mi.mesh.surface_get_material(0)
	return null


func _criar_shader_de_material(mat_base: Material) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = RecorteShader
	if mat_base is StandardMaterial3D:
		var std := mat_base as StandardMaterial3D
		sm.set_shader_parameter("albedo_color", std.albedo_color)
		if std.albedo_texture != null:
			sm.set_shader_parameter("albedo_tex", std.albedo_texture)
			sm.set_shader_parameter("has_albedo_tex", true)
		else:
			sm.set_shader_parameter("has_albedo_tex", false)
		sm.set_shader_parameter("roughness_val", std.roughness)
		sm.set_shader_parameter("metallic_val", std.metallic)
		sm.set_shader_parameter("use_triplanar", std.uv1_triplanar)
		sm.set_shader_parameter("uv1_scale", std.uv1_scale)
		sm.set_shader_parameter("uv1_offset", std.uv1_offset)
		sm.set_shader_parameter("use_emission", std.emission_enabled)
		if std.emission_enabled:
			sm.set_shader_parameter("emission_color", std.emission)
			sm.set_shader_parameter("emission_energy", std.emission_energy_multiplier)
			if std.emission_texture != null:
				sm.set_shader_parameter("emission_tex", std.emission_texture)
				sm.set_shader_parameter("has_emission_tex", true)
			else:
				sm.set_shader_parameter("has_emission_tex", false)
	return sm


func atualizar(delta: float, camera: Camera3D, lider: Node3D, companheiro: Node3D) -> void:
	if not _inicializado or camera == null or lider == null:
		return

	var cam_pos := camera.global_position
	var pos_lider := lider.global_position + Vector3(0.0, 0.72, 0.0)
	var pos_comp := (companheiro.global_position + Vector3(0.0, 0.72, 0.0)) if companheiro != null else pos_lider

	# 4 pontos de sondagem (cabeça e centro do líder + companheiro) para detectar cobertura antes de sumirem
	var alvos: Array[Vector3] = [
		lider.global_position + Vector3(0.0, 1.05, 0.0),
		lider.global_position + Vector3(0.0, 0.42, 0.0),
		pos_comp,
	]

	for est in _estruturas:
		var aabb: AABB = est["aabb"]
		var bloqueando := false
		for alvo in alvos:
			# Só testa construções que tenham parte mais próxima da câmera (Z maior ou distância menor) que o personagem
			var hit = aabb.intersects_segment(cam_pos, alvo)
			if hit != null:
				var hit_pt: Vector3 = hit
				var dist_hit := cam_pos.distance_squared_to(hit_pt)
				var dist_alvo := cam_pos.distance_squared_to(alvo)
				if dist_hit < dist_alvo - 0.35:
					bloqueando = true
					break

		var forca: float = float(est["forca"])
		var alvo_forca := 1.0 if bloqueando else 0.0
		var vel := 8.0 if bloqueando else 6.0
		forca = move_toward(forca, alvo_forca, delta * vel)
		est["forca"] = forca

		if forca > 0.005:
			est["ativo"] = true
			for m_info in est["malhas"]:
				var mi: MeshInstance3D = m_info["mesh_node"]
				if not is_instance_valid(mi):
					continue
				var sm: ShaderMaterial = m_info["shader_mat"]
				if sm == null:
					sm = _criar_shader_de_material(m_info["mat_base"])
					m_info["shader_mat"] = sm
				if mi.material_override != sm:
					mi.material_override = sm
				sm.set_shader_parameter("cam_world_pos", cam_pos)
				sm.set_shader_parameter("player_world_pos", pos_lider)
				sm.set_shader_parameter("companion_world_pos", pos_comp)
				sm.set_shader_parameter("cutout_strength", forca)
			for s_info in est["sprites"]:
				var sp: Sprite3D = s_info["sprite"]
				if is_instance_valid(sp):
					var base_a: float = float(s_info["alpha_base"])
					sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
					sp.modulate.a = lerpf(base_a, base_a * 0.34, forca)
		elif bool(est["ativo"]):
			est["ativo"] = false
			for m_info in est["malhas"]:
				var mi: MeshInstance3D = m_info["mesh_node"]
				if is_instance_valid(mi):
					mi.material_override = m_info["override_orig"]
			for s_info in est["sprites"]:
				var sp: Sprite3D = s_info["sprite"]
				if is_instance_valid(sp):
					sp.modulate.a = float(s_info["alpha_base"])
					sp.alpha_cut = int(s_info["alpha_cut_orig"])

	# Árvores altas na frente dos irmãos ficam suavemente translúcidas
	for item in _sprites_frente:
		var sp: Sprite3D = item["sprite"]
		if not is_instance_valid(sp):
			continue
		var aabb: AABB = item["aabb"]
		var cobrindo := false
		for alvo in alvos:
			var hit = aabb.intersects_segment(cam_pos, alvo)
			if hit != null:
				var hit_pt: Vector3 = hit
				if cam_pos.distance_squared_to(hit_pt) < cam_pos.distance_squared_to(alvo) - 0.25:
					cobrindo = true
					break
		var base_a: float = float(item["alpha_base"])
		var alvo_a := base_a * 0.34 if cobrindo else base_a
		var cur_a: float = move_toward(float(item["alpha_atual"]), alvo_a, delta * 4.5)
		item["alpha_atual"] = cur_a
		if cur_a < base_a - 0.02:
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		else:
			sp.alpha_cut = int(item["alpha_cut_orig"])
		sp.modulate.a = cur_a
