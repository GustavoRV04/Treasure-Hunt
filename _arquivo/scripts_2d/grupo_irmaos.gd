extends Node2D
## Os dois irmãos juntos na tela, como aprovado na versão jogável 4:
## o não controlado segue deslocado para o lado e, ao parar, se acomoda
## ao lado do líder olhando para a mesma direção, não exatamente atrás.
## Tab troca quem lidera a qualquer momento. A câmera acompanha o líder.
## Fica no nó raiz da cena, que precisa ter os filhos Dante e Kael.
@export var distancia_lateral: float = 52.0 # distância ao lado do líder
@export var distancia_atras: float = 10.0 # leve atraso enquanto anda
@export var velocidade_maxima: float = 195.0 # um pouco acima do líder, para alcançar
@export var zona_morta: float = 6.0 # perto o bastante: para de andar
@export var distancia_teleporte: float = 420.0 # ficou muito para trás: reaparece ao lado
var lider: CharacterBody2D
var companheiro: CharacterBody2D

func _ready() -> void:
	lider = get_node_or_null("Dante") as CharacterBody2D
	companheiro = get_node_or_null("Kael") as CharacterBody2D
	_aplicar_papeis()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_focus_next"): # Tab
		trocar_lider()

func trocar_lider() -> void:
	if lider == null or companheiro == null:
		return
	var anterior := lider
	lider = companheiro
	companheiro = anterior
	_aplicar_papeis()

func _aplicar_papeis() -> void:
	if lider == null or companheiro == null:
		return
	lider.set("controlado", true)
	companheiro.set("controlado", false)
	companheiro.velocity = Vector2.ZERO
	var camera := lider.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.make_current()

func _physics_process(delta: float) -> void:
	if lider == null or companheiro == null:
		return
	var olhar := Vector2.DOWN
	var valor = lider.get("direcao_olhar")
	if valor is Vector2 and valor != Vector2.ZERO:
		olhar = valor.normalized()
	var lado := Vector2(-olhar.y, olhar.x) # perpendicular à direção do líder
	# Mantém o companheiro do lado em que ele já está, para não cruzar o líder.
	var sinal := 1.0
	if (companheiro.global_position - lider.global_position).dot(lado) < 0.0:
		sinal = -1.0
	var alvo := lider.global_position + lado * sinal * distancia_lateral - olhar * distancia_atras
	var diferenca := alvo - companheiro.global_position
	var distancia := diferenca.length()
	if distancia > distancia_teleporte:
		# Porta, transição ou queda: reaparece ao lado em vez de atravessar o mapa.
		companheiro.global_position = alvo
		companheiro.velocity = Vector2.ZERO
		return
	if distancia <= zona_morta:
		companheiro.velocity = companheiro.velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		companheiro.set("direcao_olhar", olhar) # parado, olha para onde o líder olha
	else:
		# Acelera quando fica para trás e desacelera ao chegar, sem deslizar.
		var velocidade_alvo := clampf(distancia * 5.0, 0.0, velocidade_maxima)
		var desejada := diferenca.normalized() * velocidade_alvo
		companheiro.velocity = companheiro.velocity.move_toward(desejada, 900.0 * delta)
		companheiro.set("direcao_olhar", diferenca.normalized())
	companheiro.move_and_slide()
