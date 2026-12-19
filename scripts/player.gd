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
			play_character_animation("idle")
		else:
			play_character_animation("move")
	else:
		update_jump_animation()


func update_jump_animation() -> void:	
	play_character_animation("jump")
	
	if velocity.y < -FAST_VERTICAL_SPEED:
		set_character_fram(0)
	elif velocity.y < -APEX_THRESHOLD:
		set_character_fram(1)
	elif abs(velocity.y) <= APEX_THRESHOLD:
		set_character_fram(2)
	elif velocity.y < FAST_VERTICAL_SPEED:
		set_character_fram(3)
	else:
		set_character_fram(4)
	return

func play_character_animation(animationName: String) -> void:
	animated_body.play(animationName)
	animated_hair.play(animationName)
	
func set_character_fram(frameIndex: int) -> void:
	animated_body.frame = frameIndex
	animated_hair.frame = frameIndex
	
