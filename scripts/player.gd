extends CharacterBody2D

@export var SPEED: float = 160.0
@export var HIDE_SPEED: float = 70.0 # 隱蔽狀態下的較慢移動速度
@export var JUMP_VELOCITY: float = -250.0
@export var DOUBLE_JUMP_VELOCITY: float = -220.0
@export var COYOTE_TIME: float = 0.12
@export var ENEMY_COLLISION_LAYER: int = 3 # 敵人所在的物理圖層編號（地板 1、玩家 2、敵人 3）

@export_group("Dash")
@export var DASH_SPEED: float = 420.0
@export var DASH_DURATION: float = 0.10
@export var DASH_COOLDOWN: float = 0.65
@export var DASH_AIR_CONTROL: bool = false
@export var DASH_PASS_THROUGH_ENEMIES: bool = true
@export var DASH_GRANT_BRIEF_INVULN: bool = true
@export var DASH_BRIEF_INVULN_DURATION: float = 0.18

@export_group("Hurt / Knockback / Invulnerability")
@export var KNOCKBACK_SPEED_X: float = 220.0
@export var KNOCKBACK_VELOCITY_Y: float = -180.0
@export var KNOCKBACK_DURATION: float = 0.18
@export var INVULN_DURATION: float = 1.0
@export var BLINK_INTERVAL: float = 0.08
@export var CAMERA_SHAKE_MAGNITUDE: float = 7.0
@export var CAMERA_SHAKE_DURATION: float = 0.22

@onready var visuals: Node2D = $Visuals
@onready var animated_body: AnimatedSprite2D = $Visuals/Body
@onready var animated_hair: AnimatedSprite2D = $Visuals/Hair

const APEX_THRESHOLD: float = 60.0
const FAST_VERTICAL_SPEED: float = 170.0

enum HideState { NONE, ENTERING, HIDING, EXITING }
var hide_state: HideState = HideState.NONE

var jump_count: int = 0
var coyote_timer: float = 0.0
var shadow_zone_count: int = 0

var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_dir: float = 1.0
var dash_disabled_enemy_collision: bool = false

var knockback_timer: float = 0.0
var invuln_timer: float = 0.0
var blink_timer: float = 0.0
var blink_hidden: bool = false

var camera: Camera2D = null
var camera_base_offset: Vector2 = Vector2.ZERO
var shake_timer: float = 0.0

func _ready() -> void:
	if not is_in_group("player"):
		add_to_group("player")
	animated_body.animation_finished.connect(_on_animation_finished)
	call_deferred("_find_camera")

func _find_camera() -> void:
	camera = get_viewport().get_camera_2d()
	if camera != null:
		camera_base_offset = camera.offset

func _physics_process(delta: float) -> void:
	_update_hurt_timers(delta)
	_update_camera_shake(delta)
	_update_dash_timers(delta)

	# 1. 重力、土狼時間與走下平台判定（衝刺期間暫停重力）
	if dash_timer <= 0.0:
		if is_on_floor():
			jump_count = 0
			coyote_timer = COYOTE_TIME
		else:
			velocity += get_gravity() * delta
			coyote_timer -= delta
			if jump_count == 0 and coyote_timer <= 0.0:
				jump_count = 1

	# 2. 彈開期間：保留彈開速度，不被一般移動覆蓋
	if knockback_timer > 0.0:
		move_and_slide()
		update_animation()
		return

	# 3. 衝刺期間：鎖定水平衝刺速度，垂直速度歸零
	if dash_timer > 0.0:
		velocity.y = 0.0
		if DASH_AIR_CONTROL:
			var steer := Input.get_axis("move_left", "move_right")
			if steer != 0.0:
				dash_dir = signf(steer)
				visuals.scale.x = dash_dir
		velocity.x = dash_dir * DASH_SPEED
		move_and_slide()
		update_animation()
		return

	# 4. 閱讀信件，或正在播放「進入/退出躲藏(3幀過渡)」時，完全凍結移動與跳躍
	if GameManager.is_reading_popup or hide_state == HideState.ENTERING or hide_state == HideState.EXITING:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		move_and_slide()
		update_animation()
		return

	# 5. 隱蔽潛行狀態（HideState.HIDING）：可緩慢移動、不可跳躍、不可走出陰影區
	if hide_state == HideState.HIDING:
		var hide_dir := Input.get_axis("move_left", "move_right")
		if hide_dir != 0.0:
			velocity.x = hide_dir * HIDE_SPEED
		else:
			velocity.x = move_toward(velocity.x, 0, HIDE_SPEED)

		var prev_pos := global_position
		move_and_slide()

		if shadow_zone_count <= 0:
			global_position = prev_pos
			velocity.x = 0.0

		update_animation()
		return

	# 6. 正常狀態下的跳躍邏輯
	var current_max_jumps: int = 2 if GameManager.has_ability("double_jump") else 1
	if Input.is_action_just_pressed("jump") and jump_count < current_max_jumps:
		if jump_count == 0:
			velocity.y = JUMP_VELOCITY
		else:
			velocity.y = DOUBLE_JUMP_VELOCITY
		jump_count += 1
		coyote_timer = 0.0

	# 7. 正常狀態下的水平移動
	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()
	update_animation()

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_reading_popup or knockback_timer > 0.0:
		return

	if InputMap.has_action("dash") and event.is_action_pressed("dash"):
		if _can_dash():
			_start_dash()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("interact"):
		if hide_state == HideState.HIDING:
			start_unhiding()
			get_viewport().set_input_as_handled()
		elif hide_state == HideState.NONE and shadow_zone_count > 0 and is_on_floor():
			start_hiding()
			get_viewport().set_input_as_handled()

# --- Dash 短衝刺 ---
func _can_dash() -> bool:
	if not GameManager.has_ability("dash"):
		return false
	if dash_timer > 0.0 or dash_cooldown_timer > 0.0:
		return false
	if hide_state == HideState.ENTERING or hide_state == HideState.EXITING:
		return false
	return true

func _start_dash() -> void:
	# 若正在隱蔽中發動 Dash，先退出隱蔽狀態
	if hide_state == HideState.HIDING:
		hide_state = HideState.NONE
		set_enemy_collision_enabled(true)
		if invuln_timer <= 0.0:
			visuals.modulate = Color.WHITE

	var input_axis := Input.get_axis("move_left", "move_right")
	if absf(input_axis) > 0.01:
		dash_dir = signf(input_axis)
	else:
		dash_dir = -1.0 if visuals.scale.x < 0.0 else 1.0

	visuals.scale.x = dash_dir
	dash_timer = DASH_DURATION
	dash_cooldown_timer = DASH_COOLDOWN
	velocity.y = 0.0
	velocity.x = dash_dir * DASH_SPEED

	if DASH_PASS_THROUGH_ENEMIES and get_collision_mask_value(ENEMY_COLLISION_LAYER):
		dash_disabled_enemy_collision = true
		set_enemy_collision_enabled(false)

	if DASH_GRANT_BRIEF_INVULN:
		invuln_timer = maxf(invuln_timer, DASH_BRIEF_INVULN_DURATION)

	if invuln_timer <= 0.0:
		visuals.modulate = Color(0.85, 0.92, 1.0, 0.9)

func _update_dash_timers(delta: float) -> void:
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)

	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		if dash_timer == 0.0:
			_end_dash()

func _end_dash() -> void:
	if dash_disabled_enemy_collision:
		dash_disabled_enemy_collision = false
		if hide_state == HideState.NONE:
			set_enemy_collision_enabled(true)

	if invuln_timer <= 0.0:
		_restore_visual_modulate()

# --- 受傷 / 彈開 / 閃爍 / 鏡頭震動 ---
func take_damage(knockback_dir: Vector2 = Vector2.ZERO, source_pos: Vector2 = Vector2.ZERO) -> void:
	if is_undetectable() or invuln_timer > 0.0:
		return

	# 若正在躲藏中因意外觸發，先退出隱蔽並恢復敵人碰撞
	if hide_state != HideState.NONE:
		hide_state = HideState.NONE
		set_enemy_collision_enabled(true)

	dash_timer = 0.0
	if dash_disabled_enemy_collision:
		dash_disabled_enemy_collision = false

	GameManager.damage_player(1)

	# 計算彈開方向
	var dir := knockback_dir
	if dir.length_squared() < 0.001:
		var side := -1.0 if source_pos.x > global_position.x else 1.0
		dir = Vector2(side, -0.5).normalized()

	velocity.x = sign(dir.x) * KNOCKBACK_SPEED_X if dir.x != 0.0 else 0.0
	velocity.y = min(KNOCKBACK_VELOCITY_Y, dir.y * abs(KNOCKBACK_VELOCITY_Y))

	knockback_timer = KNOCKBACK_DURATION
	invuln_timer = INVULN_DURATION
	blink_timer = 0.0
	blink_hidden = true

	_start_camera_shake(CAMERA_SHAKE_MAGNITUDE, CAMERA_SHAKE_DURATION)
	_apply_hurt_blink_modulate()

func _update_hurt_timers(delta: float) -> void:
	if knockback_timer > 0.0:
		knockback_timer = maxf(0.0, knockback_timer - delta)

	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
		blink_timer += delta
		if blink_timer >= BLINK_INTERVAL:
			blink_timer = 0.0
			blink_hidden = not blink_hidden
			_apply_hurt_blink_modulate()

		if invuln_timer == 0.0:
			blink_hidden = false
			_restore_visual_modulate()

func _apply_hurt_blink_modulate() -> void:
	if visuals == null:
		return
	if blink_hidden:
		visuals.modulate = Color(1.0, 0.45, 0.45, 0.35)
	else:
		visuals.modulate = Color(1.0, 0.75, 0.75, 1.0)

func _restore_visual_modulate() -> void:
	if visuals == null:
		return
	if hide_state != HideState.NONE:
		visuals.modulate = Color(0.6, 0.6, 0.7, 0.85)
	else:
		visuals.modulate = Color.WHITE

func _start_camera_shake(magnitude: float, duration: float) -> void:
	if camera == null:
		_find_camera()
	if camera == null:
		return
	camera_base_offset = camera.offset
	shake_timer = maxf(shake_timer, duration)
	CAMERA_SHAKE_MAGNITUDE = magnitude

func _update_camera_shake(delta: float) -> void:
	if camera == null:
		return
	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)
		var ratio: float = shake_timer / maxf(0.01, CAMERA_SHAKE_DURATION)
		var strength: float = CAMERA_SHAKE_MAGNITUDE * ratio
		camera.offset = camera_base_offset + Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		)
		if shake_timer == 0.0:
			camera.offset = camera_base_offset

# --- 躲藏狀態切換流程 ---
func start_hiding() -> void:
	if dash_timer > 0.0:
		return
	hide_state = HideState.ENTERING
	if invuln_timer <= 0.0:
		visuals.modulate = Color(0.6, 0.6, 0.7, 0.85)
	set_enemy_collision_enabled(false)
	play_character_animation("hide")

func start_unhiding() -> void:
	hide_state = HideState.EXITING
	play_character_animation("unhide")

func _on_animation_finished() -> void:
	if animated_body.animation == "hide" and hide_state == HideState.ENTERING:
		hide_state = HideState.HIDING
	elif animated_body.animation == "unhide" and hide_state == HideState.EXITING:
		hide_state = HideState.NONE
		if invuln_timer <= 0.0:
			visuals.modulate = Color.WHITE
		if not dash_disabled_enemy_collision:
			set_enemy_collision_enabled(true)

func set_enemy_collision_enabled(enabled: bool) -> void:
	set_collision_mask_value(ENEMY_COLLISION_LAYER, enabled)

# --- 陰影進出計數 ---
func enter_shadow() -> void:
	shadow_zone_count += 1

func exit_shadow() -> void:
	shadow_zone_count = max(0, shadow_zone_count - 1)
	if shadow_zone_count == 0 and (hide_state == HideState.HIDING or hide_state == HideState.ENTERING):
		start_unhiding()

# 供敵人 AI 查詢（隱蔽期間、短暫無敵期間或衝刺短暫無敵期間皆不可被偵測/扣血）
func is_undetectable() -> bool:
	return hide_state != HideState.NONE or invuln_timer > 0.0

# --- 動畫控制 ---
func update_animation() -> void:
	if hide_state == HideState.ENTERING or hide_state == HideState.EXITING:
		return

	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0 and knockback_timer <= 0.0 and dash_timer <= 0.0:
		visuals.scale.x = 1.0 if direction > 0.0 else -1.0

	if hide_state == HideState.HIDING:
		if abs(velocity.x) < 1.0:
			play_character_animation("hide-idle")
		else:
			play_character_animation("hide-move")
		return

	if is_on_floor():
		if abs(velocity.x) < 1.0:
			play_character_animation("idle")
		else:
			play_character_animation("move")
	else:
		update_jump_animation()

func update_jump_animation() -> void:
	play_character_animation("jump")

	if velocity.y < -FAST_VERTICAL_SPEED:
		set_character_frame(0)
	elif velocity.y < -APEX_THRESHOLD:
		set_character_frame(1)
	elif abs(velocity.y) <= APEX_THRESHOLD:
		set_character_frame(2)
	elif velocity.y < FAST_VERTICAL_SPEED:
		set_character_frame(3)
	else:
		set_character_frame(4)

func play_character_animation(animation_name: String) -> void:
	if animated_body.animation != animation_name:
		animated_body.play(animation_name)
		animated_hair.play(animation_name)

func set_character_frame(frame_index: int) -> void:
	animated_body.frame = frame_index
	animated_hair.frame = frame_index
