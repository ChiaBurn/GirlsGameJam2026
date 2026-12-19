extends Node

var abilities: Dictionary = {
	"double_jump": false,
	"dash": false
}

var is_reading_popup: bool = false

signal ability_unlocked(ability_name: String)

func unlock_ability(ability_name: String) -> void:
	if abilities.has(ability_name) and not abilities[ability_name]:
		abilities[ability_name] = true
		ability_unlocked.emit(ability_name)
		print("[GameManager] 已解鎖能力：", ability_name)

func has_ability(ability_name: String) -> bool:
	return abilities.get(ability_name, false)
