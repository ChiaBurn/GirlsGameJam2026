extends Node

@export var max_hp: int = 3

var abilities: Dictionary = {
	"double_jump": false,
	"dash": false
}

var collected_letters: Dictionary = {}
var current_hp: int = 3
var is_reading_popup: bool = false

signal ability_unlocked(ability_name: String)
signal hp_changed(current_hp: int, max_hp: int)
signal player_died()
signal letter_collected(letter_id: String)

func _ready() -> void:
	current_hp = max_hp

func reset_run_state() -> void:
	current_hp = max_hp
	is_reading_popup = false
	hp_changed.emit(current_hp, max_hp)

func damage_player(amount: int = 1) -> int:
	if amount <= 0 or current_hp <= 0:
		return current_hp
	current_hp = max(0, current_hp - amount)
	hp_changed.emit(current_hp, max_hp)
	print("[GameManager] 玩家剩餘生命值：", current_hp, "/", max_hp)
	if current_hp <= 0:
		player_died.emit()
		print("[GameManager] 玩家生命值歸零！")
	return current_hp

func heal_player(amount: int = 1) -> void:
	if amount <= 0:
		return
	current_hp = min(max_hp, current_hp + amount)
	hp_changed.emit(current_hp, max_hp)

func unlock_ability(ability_name: String) -> void:
	if abilities.has(ability_name) and not abilities[ability_name]:
		abilities[ability_name] = true
		ability_unlocked.emit(ability_name)
		print("[GameManager] 已解鎖能力：", ability_name)

func has_ability(ability_name: String) -> bool:
	return abilities.get(ability_name, false)

func record_letter(letter_id: String, title: String, content: String, level_id: String = "") -> void:
	if letter_id == "":
		return
	var is_new := not collected_letters.has(letter_id)
	collected_letters[letter_id] = {
		"title": title,
		"content": content,
		"level_id": level_id
	}
	if is_new:
		letter_collected.emit(letter_id)

func has_letter(letter_id: String) -> bool:
	return collected_letters.has(letter_id)
