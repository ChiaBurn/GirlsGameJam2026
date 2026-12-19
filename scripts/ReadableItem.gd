extends Area2D

@export_multiline var letter_content: String = "信件內容：你學會了二段跳！"
@export var unlock_ability_id: String = "double_jump"

var player_in_range: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false

func _unhandled_input(event: InputEvent) -> void:
	if player_in_range and not GameManager.is_reading_popup:
		if event.is_action_pressed("interact"):
			print(letter_content)
			get_viewport().set_input_as_handled()
			get_tree().call_group("letter_ui", "open_letter", letter_content, unlock_ability_id)
