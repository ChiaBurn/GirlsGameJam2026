extends CharacterBody2D

@export var patrol_speed: float = 45.0
@export var alert_speed: float = 65.0
@export var initial_facing: int = -1 # 預設面向 -1（左）
@export var sprite_faces_left: bool = true # 若素材原本朝右，請在 Inspector 改為 false
@export var vision_faces_left: bool = true # 若編輯器中 VisionArea 原本在右側，請改為 false
@export var turn_cooldown: float = 0.25
@export var floor_check_offset_x: float = 16.0
@export var floor_check_offset_y: float = 0.0
@export var floor_check_depth: float = 48.0
@export var debug_vision: bool = true

@onready var sprite: Sprite2D = $Sprite2D
@onready var vision_area: Area2D = $VisionArea
@onready var floor_check: RayCast2D = get_node_or_null("FloorCheck")

var facing: int = -1
var turn_timer: float = 0.0
var player_in_sight: Node2D = null
var is_alerted: bool = false

func _ready() -> void:
	facing = -1 if initial_facing < 0 else 1
	_apply_facing()

	vision_area.body_entered.connect(_on_vision_body_entered)
	vision_area.body_exited.connect(_on_vision_body_exited)

	if floor_check != null:
		floor_check.enabled = true

	# 進場時若玩家已經在視野框內，立刻同步一次
	call_deferred("_sync_initial_overlapping_bodies")

func _sync_initial_overlapping_bodies() -> void:
	if vision_area == null or not vision_area.monitoring:
		return
	for body in vision_area.get_overlapping_bodies():
		if body is Node2D and body.is_in_group("player"):
			player_in_sight = body
			if debug_vision:
				print("[EnemyGuard] 初始重疊偵測到玩家：", body.name)
			break

func _physics_process(delta: float) -> void:
	if turn_timer > 0.0:
		turn_timer -= delta

	# 重力
	if not is_on_floor():
		velocity += get_gravity() * delta

	# 視野偵測（明確宣告 bool 避免 := 型別推斷錯誤）
	if player_in_sight != null:
		var undetectable: bool = false
		if player_in_sight.has_method("is_undetectable"):
			undetectable = bool(player_in_sight.call("is_undetectable"))

		if undetectable:
			if is_alerted:
				lose_player()
		else:
			if not is_alerted:
				spot_player(player_in_sight)

	# 巡邏 / 警戒移動
	var move_speed := alert_speed if is_alerted else patrol_speed
	velocity.x = facing * move_speed

	move_and_slide()

	# 碰到牆壁折返
	if is_on_wall() and turn_timer <= 0.0:
		print("[EnemyGuard] turn by wall at ", global_position, " facing=", facing)
		_flip_direction()

	# 碰到懸崖邊緣折返（著地時才檢查）
	if is_on_floor() and floor_check != null and turn_timer <= 0.0:
		floor_check.force_raycast_update()
		if not floor_check.is_colliding():
			print("[EnemyGuard] turn by cliff at ", global_position, " facing=", facing)
			_flip_direction()

	# 碰到玩家身體也觸發受傷（若玩家未處於隱蔽/無敵狀態）
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is Node and collider.is_in_group("player"):
			_try_damage_player(collider)

func _flip_direction() -> void:
	facing *= -1
	turn_timer = turn_cooldown
	_apply_facing()

func _apply_facing() -> void:
	var is_moving_left := facing < 0
	if sprite != null:
		sprite.flip_h = not is_moving_left if sprite_faces_left else is_moving_left
	if vision_area != null:
		# 編輯器中 VisionArea 在左側時：向左走維持 1.0，向右走翻轉為 -1.0
		vision_area.scale.x = (1.0 if is_moving_left else -1.0) if vision_faces_left else (-1.0 if is_moving_left else 1.0)
	if floor_check != null:
		floor_check.position = Vector2(facing * floor_check_offset_x, floor_check_offset_y)
		floor_check.target_position = Vector2(0.0, floor_check_depth)

func _on_vision_body_entered(body: Node2D) -> void:
	if debug_vision:
		print("[EnemyGuard] body_entered: ", body.name, " groups=", body.get_groups())
	if body.is_in_group("player"):
		player_in_sight = body
		_try_damage_player(body)

func _on_vision_body_exited(body: Node2D) -> void:
	if debug_vision:
		print("[EnemyGuard] body_exited: ", body.name)
	if body == player_in_sight:
		player_in_sight = null
		lose_player()

func _try_damage_player(target: Node2D) -> void:
	if target == null:
		return
	if target.has_method("is_undetectable") and bool(target.call("is_undetectable")):
		return
	if target.has_method("take_damage"):
		var dir_x := -1.0 if target.global_position.x < global_position.x else 1.0
		target.take_damage(Vector2(dir_x, -0.4).normalized(), global_position)

func spot_player(target: Node2D) -> void:
	is_alerted = true
	print("[EnemyGuard] 發現玩家！")

func lose_player() -> void:
	is_alerted = false
	print("[EnemyGuard] 失去玩家目標！")
