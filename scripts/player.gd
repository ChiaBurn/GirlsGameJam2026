extends CharacterBody2D

@export var SPEED: float = 160.0
@export var HIDE_SPEED: float = 70.0 # 隱蔽狀態下的較慢移動速度
@export var JUMP_VELOCITY: float = -250.0
@export var DOUBLE_JUMP_VELOCITY: float = -220.0
@export var COYOTE_TIME: float = 0.12
@export var ENEMY_COLLISION_LAYER: int = 2 # 敵人所在的物理圖層編號（請依你的專案設定調整）

@onready var visuals = $Visuals
@onready var animated_body = $Visuals/Body
@onready var animated_hair = $Visuals/Hair

const APEX_THRESHOLD: float = 60.0
const FAST_VERTICAL_SPEED: float = 170.0

enum HideState { NONE, ENTERING, HIDING, EXITING }
var hide_state: HideState = HideState.NONE

var jump_count: int = 0
var coyote_timer: float = 0.0
var shadow_zone_count: int = 0

func _ready() -> void:
	# 監聽動畫播放完畢訊號，用來銜接 hide -> hide-idle 以及 unhide -> idle
	animated_body.animation_finished.connect(_on_animation_finished)

func _physics_process(delta: float) -> void:
	# 1. 重力、土狼時間與走下平台判定
	if is_on_floor():
		jump_count = 0
		coyote_timer = COYOTE_TIME
	else:
		velocity += get_gravity() * delta
		coyote_timer -= delta
		if jump_count == 0 and coyote_timer <= 0.0:
			jump_count = 1

	# 2. 閱讀信件，或正在播放「進入/退出躲藏(3幀過渡)」時，完全凍結移動與跳躍
	if GameManager.is_reading_popup or hide_state == HideState.ENTERING or hide_state == HideState.EXITING:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		move_and_slide()
		update_animation()
		return

	# 3. 隱蔽潛行狀態（HideState.HIDING）：可緩慢移動、不可跳躍、不可走出陰影區
	if hide_state == HideState.HIDING:
		var direction := Input.get_axis("move_left", "move_right")
		if direction:
			velocity.x = direction * HIDE_SPEED
		else:
			velocity.x = move_toward(velocity.x, 0, HIDE_SPEED)
		
		# 記錄移動前的位置，防止走出陰影邊界
		var prev_pos := global_position
		move_and_slide()
		
		# 強制更新物理重疊判定，若這一步踏出了陰影區，立刻退回原位！
		if shadow_zone_count <= 0:
			global_position = prev_pos
			velocity.x = 0.0
			
		update_animation()
		return

	# 4. 正常狀態下的跳躍邏輯
	var current_max_jumps: int = 2 if GameManager.has_ability("double_jump") else 1
	if Input.is_action_just_pressed("jump") and jump_count < current_max_jumps:
		if jump_count == 0:
			velocity.y = JUMP_VELOCITY
		else:
			velocity.y = DOUBLE_JUMP_VELOCITY
		jump_count += 1
		coyote_timer = 0.0

	# 5. 正常狀態下的水平移動
	var direction := Input.get_axis("move_left", "move_right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()
	update_animation()

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_reading_popup:
		return

	if event.is_action_pressed("interact"):
		if hide_state == HideState.HIDING:
			# 隱蔽中再次按互動鍵 -> 播放 3 幀 unhide 動畫
			start_unhiding()
			get_viewport().set_input_as_handled()
		elif hide_state == HideState.NONE and shadow_zone_count > 0 and is_on_floor():
			# 在陰影區且著地 -> 播放 3 幀 hide 動畫
			start_hiding()
			get_viewport().set_input_as_handled()

# --- 躲藏狀態切換流程 ---
func start_hiding() -> void:
	hide_state = HideState.ENTERING
	visuals.modulate = Color(0.6, 0.6, 0.7, 0.85)
	set_enemy_collision_enabled(false) # 關閉與敵人的物理碰撞
	play_character_animation("hide")

func start_unhiding() -> void:
	hide_state = HideState.EXITING
	play_character_animation("unhide")

func _on_animation_finished() -> void:
	if animated_body.animation == "hide" and hide_state == HideState.ENTERING:
		hide_state = HideState.HIDING
	elif animated_body.animation == "unhide" and hide_state == HideState.EXITING:
		hide_state = HideState.NONE
		visuals.modulate = Color.WHITE
		set_enemy_collision_enabled(true) # 恢復與敵人的物理碰撞

# 控制是否會與敵人發生實體碰撞
func set_enemy_collision_enabled(enabled: bool) -> void:
	set_collision_mask_value(ENEMY_COLLISION_LAYER, enabled)

# --- 陰影進出計數 ---
func enter_shadow() -> void:
	shadow_zone_count += 1

func exit_shadow() -> void:
	shadow_zone_count = max(0, shadow_zone_count - 1)
	# 萬一陰影是動態消失或移動的，確保角色不會卡在無陰影的地方
	if shadow_zone_count == 0 and (hide_state == HideState.HIDING or hide_state == HideState.ENTERING):
		start_unhiding()

# 供敵人 AI 查詢（包含過渡動畫期間也算不可被偵測）
func is_undetectable() -> bool:
	return hide_state != HideState.NONE

# --- 動畫控制 ---
func update_animation() -> void:
	# 正在播放 3 幀 hide 或 unhide 過渡動畫時，不覆蓋動畫狀態
	if hide_state == HideState.ENTERING or hide_state == HideState.EXITING:
		return

	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0:
		visuals.scale.x = 1.0 if direction > 0 else -1.0
	
	if hide_state == HideState.HIDING:
		if abs(velocity.x) < 1.0:
			play_character_animation("hide-idle")
		else:
			play_character_animation("hide-move")
		return

	if is_on_floor():
		if velocity.x == 0:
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
