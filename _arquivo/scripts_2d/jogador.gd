extends CharacterBody2D
## Um dos irmãos. Quem está controlado anda com setas ou WASD;
## o outro é movido pelo grupo_irmaos.gd, seguindo ao lado do líder.
## Comentários em português para o senhor alterar depois.
@export var nome_personagem: String = "dante" # "dante" ou "kael"
@export var velocidade: float = 150.0
var controlado: bool = false
var direcao_olhar: Vector2 = Vector2.DOWN

func _ready() -> void:
	_criar_corpo_provisorio()

func _physics_process(_delta: float) -> void:
	if not controlado:
		return
	var entrada := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if entrada == Vector2.ZERO:
		# WASD também funciona, sem precisar configurar o mapa de entrada.
		entrada = Vector2(
			int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
		)
	if entrada.length() > 1.0:
		entrada = entrada.normalized()
	velocity = entrada * velocidade
	if entrada != Vector2.ZERO:
		direcao_olhar = entrada.normalized()
	move_and_slide()

func _criar_corpo_provisorio() -> void:
	# Enquanto o sprite do PixelLab não entra, desenha um corpo simples
	# para o irmão não ficar invisível no teste: Dante azul, Kael verde.
	# Ao colocar a textura no nó Sprite, este corpo some sozinho.
	var sprite := get_node_or_null("Sprite") as Sprite2D
	if sprite != null and sprite.texture != null:
		return
	var cor_manto := Color(0.16, 0.28, 0.55) if nome_personagem == "dante" else Color(0.15, 0.42, 0.25)
	var manto := Polygon2D.new()
	manto.name = "CorpoProvisorio"
	manto.color = cor_manto
	manto.polygon = PackedVector2Array([
		Vector2(-16, 26), Vector2(-11, -14), Vector2(0, -22),
		Vector2(11, -14), Vector2(16, 26)
	])
	add_child(manto)
	var cabeca := Polygon2D.new()
	cabeca.name = "CabecaProvisoria"
	cabeca.color = Color(0.85, 0.68, 0.55)
	cabeca.polygon = PackedVector2Array([
		Vector2(-8, -34), Vector2(8, -34), Vector2(10, -20),
		Vector2(5, -13), Vector2(-5, -13), Vector2(-10, -20)
	])
	add_child(cabeca)
