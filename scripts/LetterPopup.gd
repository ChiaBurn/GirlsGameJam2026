extends Control

@onready var content_label: Label = $Panel/ContentLabel
var pending_ability: String = ""

func _ready() -> void:
	hide()
	add_to_group("letter_ui")

func open_letter(text: String, ability_id: String = "") -> void:
	content_label.text = text
	pending_ability = ability_id
	GameManager.is_reading_popup = true
	show()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
		
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_letter()

func close_letter() -> void:
	hide()
	GameManager.is_reading_popup = false
	
	if pending_ability != "":
		GameManager.unlock_ability(pending_ability)
		pending_ability = ""
