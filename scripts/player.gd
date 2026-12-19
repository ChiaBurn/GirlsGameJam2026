extends CharacterBody2D

@export var SPEED: float = 160.0
@export var JUMP_VELOCITY: float = -250.0
@export var DOUBLE_JUMP_VELOCITY: float = -220.0
@export var MAX_JUMPS: int = 2

@onready var visuals = $Visuals
@onready var animated_body = $Visuals/Body
@onready var animated_hair = $Visuals/Hair

const APEX_THRESHOLD: float = 60.0
const FAST_VERTICAL_SPEED: float = 170.0

var jump_count: int = 0

func _physics_process(delta: float) -> void:
	# 1. 重力與平台邊緣判定
	if is_on_floor():
		jump_count = 0
	else:
		velocity += get_gravity() * delta
		# 若沒有按跳躍就離開地面（走下平台），直接消耗掉一段跳機會，只剩 1 次跳
		if jump_count == 0:
			jump_count = 1

	# 2. 處理跳躍（走下平台後 jump_count 為 1，按下跳躍會直接觸發 DOUBLE_JUMP_VELOCITY）
	if Input.is_action_just_pressed("jump") and jump_count < MAX_JUMPS:
		if jump_count == 0:
			velocity.y = JUMP_VELOCITY
		else:
			velocity.y = DOUBLE_JUMP_VELOCITY
		jump_count += 1

	# 3. 水平移動
	var direction := Input.get_axis("move_left", "move_right")
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	# 4. 執行物理移動與更新動畫
	move_and_slide()
	update_animation()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		print("interact!")

func update_animation() -> void:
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
