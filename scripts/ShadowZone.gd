extends Area2D

@export var required_letter_id: String = "" # 留空＝預設已點亮；有填＝蒐集到對應信件才點亮

@onready var shadow_visual: CanvasItem = get_node_or_null("ShadowVisual")
@onready var candle_off_sprite: CanvasItem = get_node_or_null("CandleOffSprite")
@onready var candle_on_sprite: CanvasItem = get_node_or_null("CandleOnSprite")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")

var is_lit: bool = false
var tracked_players: Array[Node2D] = []

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	var letter_id: String = required_letter_id.strip_edges()
	var should_light: bool = (letter_id == "")

	if letter_id != "":
		if GameManager.has_method("has_letter") and bool(GameManager.call("has_letter", letter_id)):
			should_light = true
		elif GameManager.has_signal("letter_collected"):
			GameManager.letter_collected.connect(_on_letter_collected)

	call_deferred("_apply_initial_state", should_light)

func _apply_initial_state(should_light: bool) -> void:
	if should_light:
		ignite()
	else:
		is_lit = false
		_apply_visual_and_collision(false)

func _on_letter_collected(letter_id: String) -> void:
	if letter_id == required_letter_id.strip_edges():
		ignite()

func ignite() -> void:
	if is_lit:
		return
	is_lit = true
	_apply_visual_and_collision(true)
	_sync_overlapping_players()

func _apply_visual_and_collision(lit: bool) -> void:
	if candle_off_sprite != null:
		candle_off_sprite.visible = not lit
	if candle_on_sprite != null:
		candle_on_sprite.visible = lit
	if shadow_visual != null:
		shadow_visual.visible = lit

	monitoring = lit
	monitorable = lit
	if collision_shape != null:
		collision_shape.disabled = not lit

func _sync_overlapping_players() -> void:
	if not is_lit:
		return
	for body in get_overlapping_bodies():
		if body is Node2D and body.is_in_group("player"):
			_register_player(body)

func _register_player(player: Node2D) -> void:
	if player in tracked_players:
		return
	tracked_players.append(player)
	if player.has_method("enter_shadow"):
		player.call("enter_shadow")

func _on_body_entered(body: Node2D) -> void:
	if not is_lit:
		return
	if body.is_in_group("player"):
		_register_player(body)

func _on_body_exited(body: Node2D) -> void:
	if body in tracked_players:
		tracked_players.erase(body)
		if body.has_method("exit_shadow"):
			body.call("exit_shadow")
