extends CharacterBody2D

@export var patrol_speed: float = 95.0
@export var alert_speed: float = 140.0
@export var initial_facing: int = -1 # 預設面向 -1（左）
@export var sprite_faces_left: bool = true # 若狗素材原本朝右，請改為 false
@export var vision_faces_left: bool = true # 編輯器中紅框若往左凸出，維持 true；往右凸出改 false
@export var turn_pause_duration: float = 0.6 # 轉向前的停頓秒數
@export var turn_cooldown: float = 0.2
@export var floor_check_offset_x: float = 18.0
@export var floor_check_offset_y: float = 0.0
@export var floor_check_depth: float = 48.0
@export var damage_on_vision_enter: bool = true
@export var debug_vision: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var vision_area: Area2D = $VisionArea
@onready var floor_check: RayCast2D = get_node_or_null("FloorCheck")

var facing: int = -1
var turn_timer: float = 0.0
var turn_pause_timer: float = 0.0
var pending_turn: bool = false
var player_in_sight: Node2D = null
var is_alerted: bool = false

var vision_base_x: float = 0.0
var vision_base_scale_x: float = 1.0

func _ready() -> void:
	facing = -1 if initial_facing < 0 else 1

	if vision_area != null:
		vision_base_x = vision_area.position.x
		vision_base_scale_x = absf(vision_area.scale.x) if not is_zero_approx(vision_area.scale.x) else 1.0
		vision_area.body_entered.connect(_on_vision_body_entered)
		vision_area.body_exited.connect(_on_vision_body_exited)

	_apply_facing()
	_play_anim("idle")

	if floor_check != null:
		floor_check.enabled = true

	call_deferred("_sync_initial_overlapping_bodies")

func _sync_initial_overlapping_bodies() -> void:
	if vision_area == null or not vision_area.monitoring:
		return
	for body in vision_area.get_overlapping_bodies():
		if body is Node2D and body.is_in_group("player"):
			player_in_sight = body
			if debug_vision:
				print("[EnemyDog] 初始重疊偵測到玩家：", body.name)
			break

func _physics_process(delta: float) -> void:
	if turn_timer > 0.0:
		turn_timer -= delta

	# 重力
	if not is_on_floor():
		velocity += get_gravity() * delta

	# 視野偵測（明確宣告 bool 避免型別推斷錯誤）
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

	# 轉向停頓中：先停下並播 idle，時間到再真正翻轉
	if pending_turn:
		velocity.x = 0.0
		turn_pause_timer -= delta
		_play_anim("idle")
		move_and_slide()
		if turn_pause_timer <= 0.0:
			pending_turn = false
			_flip_direction()
		return

	# 巡邏 / 警戒移動
	var move_speed: float = alert_speed if is_alerted else patrol_speed
	velocity.x = facing * move_speed
	_play_anim("move" if is_on_floor() else "idle")

	move_and_slide()

	# 碰到牆壁或懸崖邊緣 -> 進入轉向停頓
	var hit_wall: bool = is_on_wall()
	var hit_cliff: bool = false
	if is_on_floor() and floor_check != null:
		floor_check.force_raycast_update()
		hit_cliff = not floor_check.is_colliding()

	if (hit_wall or hit_cliff) and turn_timer <= 0.0:
		if debug_vision:
			print("[EnemyDog] pause to turn (wall=", hit_wall, ", cliff=", hit_cliff, ") at ", global_position)
		pending_turn = true
		turn_pause_timer = turn_pause_duration
		velocity.x = 0.0
		_play_anim("idle")

	# 碰到玩家身體觸發受傷
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is Node2D and collider.is_in_group("player"):
			_try_damage_player(collider)

func _flip_direction() -> void:
	facing *= -1
	turn_timer = turn_cooldown
	_apply_facing()

func _apply_facing() -> void:
	var is_moving_left: bool = facing < 0
	if sprite != null:
		sprite.flip_h = not is_moving_left if sprite_faces_left else is_moving_left
	if vision_area != null:
		# 編輯器中紅框朝左（vision_faces_left = true）時：向左走維持正倍率，向右走翻轉為負倍率
		var flip_sign: float = (1.0 if is_moving_left else -1.0) if vision_faces_left else (-1.0 if is_moving_left else 1.0)
		vision_area.scale.x = flip_sign * vision_base_scale_x
		if absf(vision_base_x) > 0.5:
			vision_area.position.x = flip_sign * absf(vision_base_x)
	if floor_check != null:
		floor_check.position = Vector2(facing * floor_check_offset_x, floor_check_offset_y)
		floor_check.target_position = Vector2(0.0, floor_check_depth)

func _play_anim(anim_name: String) -> void:
	if sprite != null and sprite.sprite_frames != null:
		if sprite.sprite_frames.has_animation(anim_name) and sprite.animation != anim_name:
			sprite.play(anim_name)

func _on_vision_body_entered(body: Node2D) -> void:
	if debug_vision:
		print("[EnemyDog] body_entered: ", body.name)
	if body.is_in_group("player"):
		player_in_sight = body
		if damage_on_vision_enter:
			_try_damage_player(body)

func _on_vision_body_exited(body: Node2D) -> void:
	if debug_vision:
		print("[EnemyDog] body_exited: ", body.name)
	if body == player_in_sight:
		player_in_sight = null
		lose_player()

func _try_damage_player(target: Node2D) -> void:
	if target == null:
		return
	if target.has_method("is_undetectable") and bool(target.call("is_undetectable")):
		return
	if target.has_method("take_damage"):
		var dir_x: float = -1.0 if target.global_position.x < global_position.x else 1.0
		target.take_damage(Vector2(dir_x, -0.4).normalized(), global_position)

func spot_player(target: Node2D) -> void:
	if is_alerted:
		return
	is_alerted = true
	print("[EnemyDog] 發現玩家！", target.name)

func lose_player() -> void:
	if not is_alerted:
		return
	is_alerted = false
	print("[EnemyDog] 失去玩家目標！")
