extends CharacterBody2D

@onready var vision_area: Area2D = $VisionArea

var player_in_sight: Node2D = null
var is_alerted: bool = false

func _ready() -> void:
	vision_area.body_entered.connect(_on_vision_body_entered)
	vision_area.body_exited.connect(_on_vision_body_exited)

func _on_vision_body_entered(body: Node2D) -> void:
	print("_on_vision_body_entered")
	if body.is_in_group("player"):
		player_in_sight = body

func _on_vision_body_exited(body: Node2D) -> void:
	print("_on_vision_body_exited")
	if body == player_in_sight:
		player_in_sight = null
		lose_player()

func _physics_process(delta: float) -> void:
	if player_in_sight != null:
		if player_in_sight.has_method("is_undetectable") and player_in_sight.is_undetectable():
			if is_alerted:
				lose_player()
		else:
			if not is_alerted:
				spot_player(player_in_sight)

func spot_player(target: Node2D) -> void:
	is_alerted = true
	print("[Enemy] 發現玩家！")

func lose_player() -> void:
	is_alerted = false
	print("[Enemy] 失去玩家目標！")
