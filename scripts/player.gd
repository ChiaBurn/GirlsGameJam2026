extends CharacterBody2D


@export var SPEED = 160.0
@export var JUMP_VELOCITY = -250.0

@onready var visuals = $Visuals
@onready var animated_body = $Visuals/Body
@onready var animated_hair = $Visuals/Hair

# 判定滯空頂點的速度閾值（數值越小，停留在 Frame 2 的時間越短）
@onready var  APEX_THRESHOLD: float = 80.0
# 判定高速上升/下落的閾值（可依據你的 JUMP_VELOCITY 與重力微調）
@onready var  FAST_VERTICAL_SPEED: float = 250.0

func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var direction := Input.get_axis("move_left", "move_right")

	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	update_animation()
	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		print("interact!")
		
func update_animation() -> void:
	var direction := Input.get_axis("move_left", "move_right")

	if direction != 0:
		visuals.scale.x = 1.0 if direction > 0 else -1.0
		
	
	if is_on_floor():
		if velocity.x == 0:
			animated_body.play("idle")
			animated_hair.play("idle")
		else:
			animated_body.play("move")
			animated_hair.play("move")
	else:
		update_jump_animation()


func update_jump_animation() -> void:	
	animated_body.play("jump")
	animated_hair.play("jump")
	
	if velocity.y < -FAST_VERTICAL_SPEED:
		animated_body.frame = 0
		animated_hair.frame = 0
	elif velocity.y < -APEX_THRESHOLD:
		animated_body.frame = 1  # 減速上升
		animated_hair.frame = 1
	elif abs(velocity.y) <= APEX_THRESHOLD:
		animated_body.frame = 2  # 最高點滯空過渡
		animated_hair.frame = 2
	elif velocity.y < FAST_VERTICAL_SPEED:
		animated_body.frame = 3  # 開始下落
		animated_hair.frame = 3
	else:
		animated_body.frame = 4  # 快速下落
		animated_hair.frame = 4
	return
