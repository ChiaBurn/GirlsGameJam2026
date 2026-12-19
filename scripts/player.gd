extends CharacterBody2D

@export var SPEED: float = 160.0
@export var JUMP_VELOCITY: float = -250.0
@export var DOUBLE_JUMP_VELOCITY: float = -220.0
@export var COYOTE_TIME: float = 0.12

@onready var visuals = $Visuals
@onready var animated_body = $Visuals/Body
@onready var animated_hair = $Visuals/Hair

const APEX_THRESHOLD: float = 60.0
const FAST_VERTICAL_SPEED: float = 170.0

var jump_count: int = 0
var coyote_timer: float = 0.0
var shadow_zone_count: int = 0
var is_hiding: bool = false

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

	# 2. 閱讀信件或陰影躲藏時，凍結水平移動與跳躍
	if GameManager.is_reading_popup or is_hiding:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		move_and_slide()
		update_animation()
		return

	# 3. 動態讀取全域單例中的二段跳狀態
	var current_max_jumps: int = 2 if GameManager.has_ability("double_jump") else 1

	# 4. 處理跳躍（包含土狼時間內的一段跳，以及空中二段跳）
	if Input.is_action_just_pressed("jump") and jump_count < current_max_jumps:
		if jump_count == 0:
			velocity.y = JUMP_VELOCITY
		else:
			velocity.y = DOUBLE_JUMP_VELOCITY
		jump_count += 1
		coyote_timer = 0.0

	# 5. 水平移動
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
		if is_hiding:
			set_hiding(false)
			get_viewport().set_input_as_handled()
		elif shadow_zone_count > 0 and is_on_floor():
			set_hiding(true)
			get_viewport().set_input_as_handled()

# --- 陰影躲藏與敵人偵測介面 ---
func enter_shadow() -> void:
	shadow_zone_count += 1	

func exit_shadow() -> void:
	shadow_zone_count = max(0, shadow_zone_count - 1)
	if shadow_zone_count == 0 and is_hiding:
		set_hiding(false)

func set_hiding(hiding: bool) -> void:
	is_hiding = hiding
	visuals.modulate = Color(0.6, 0.6, 0.7, 0.85) if is_hiding else Color.WHITE

func is_undetectable() -> bool:
	return is_hiding

# --- 動畫控制 ---
func update_animation() -> void:
	if is_hiding:
		print("play_character_animation(\"hide\")")
		return

	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0:
		visuals.scale.x = 1.0 if direction > 0 else -1.0
	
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
