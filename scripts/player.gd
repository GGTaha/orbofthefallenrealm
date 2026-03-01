extends CharacterBody2D

signal jumped(is_ground_jump: bool)
signal hit_ground()
signal attacked() 
signal health_changed(new_health: int) 
signal player_died()

# --- STATS, COMBAT & HEALING VARIABLES ---
@export_group("Player Stats")
@export var max_health: int = 5
@export var time_before_heal: float = 3.0 # Seconds without damage before healing starts
@export var heal_interval: float = 1.0    # Seconds between each +1 HP heal
@export var hit_stop_duration: float = 0.1 # How long the game freezes when hit

var current_health: int
var is_hurt: bool = false
var is_dead: bool = false
var is_attacking: bool = false 

var heal_delay_timer: Timer
var heal_tick_timer: Timer

@export_group("Combat")
@export var bullet_scene: PackedScene 
@export var aim_at_mouse: bool = true 
@onready var bullet_spawn_point = $Marker2D 

# --- INPUT ACTIONS ---
@export_group("Input Actions")
@export var input_left : String = "move_left"
@export var input_right : String = "move_right"
@export var input_jump : String = "jump"
@export var input_attack : String = "attack" 

# --- MOVEMENT VARIABLES ---
@export_group("Movement")
@export var max_acceleration: float = 10000.0
@export var friction: float = 20.0

@export_group("Jump Settings")
@export var max_jump_height: float = 100.0 
@export var min_jump_height: float = 30.0 
@export var double_jump_height: float = 100.0 
@export var jump_duration: float = 0.3 
@export var falling_gravity_multiplier: float = 1.5 
@export var max_jump_amount: int = 2 
@export var can_hold_jump : bool = false
@export var coyote_time : float = 0.1
@export var jump_buffer : float = 0.1

# --- CALCULATED PHYSICS ---
var default_gravity : float
var jump_velocity : float
var double_jump_velocity : float
var release_gravity_multiplier : float

# --- STATE MACHINES ---
enum JumpType {NONE, GROUND, AIR}
var current_jump_type: JumpType = JumpType.NONE
var jumps_left : int
var holding_jump := false
var _was_on_ground: bool = false

# --- NODES ---
@onready var sprite = $AnimatedSprite2D 
@onready var coyote_timer = Timer.new()
@onready var jump_buffer_timer = Timer.new()
@onready var col_right = $CollisionShape2D   
@onready var col_left = $CollisionShape2D2   

func _ready():
	current_health = max_health
	
	_calculate_jump_parameters()
	_setup_timers()
	_setup_healing_timers() 
	
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	sprite.frame_changed.connect(_on_sprite_frame_changed)
	
	set_facing_left(sprite.flip_h)

func _physics_process(delta: float):
	# STOP ALL PHYSICS IF DEAD
	if is_dead:
		velocity = Vector2.ZERO
		return
		
	_handle_timers_and_ground_state()
	
	var acc = Vector2.ZERO
	var direction = 0.0
	
	# Block all movement input if hurt or attacking
	if not is_hurt and not is_attacking:
		direction = Input.get_axis(input_left, input_right)
		
		if Input.is_action_just_pressed(input_attack):
			perform_attack()
			
		if Input.is_action_just_pressed(input_jump):
			holding_jump = true
			start_jump_buffer_timer()
			if (not can_hold_jump and can_ground_jump()) or can_double_jump():
				jump()
				
		if Input.is_action_just_released(input_jump):
			holding_jump = false
			
		if Input.is_action_pressed(input_jump) and can_ground_jump() and can_hold_jump:
			jump()
	
	acc.x = direction * max_acceleration
	
	var gravity = apply_gravity_multipliers_to(default_gravity)
	acc.y = gravity
	
	velocity.x *= 1.0 / (1.0 + (delta * friction))
	velocity += acc * delta
	
	_was_on_ground = is_feet_on_ground()
	move_and_slide()
	
	_handle_animations(direction)

# --- HEALTH, DAMAGE & HEALING LOGIC ---
func _setup_healing_timers():
	heal_delay_timer = Timer.new()
	heal_delay_timer.one_shot = true
	heal_delay_timer.wait_time = time_before_heal
	heal_delay_timer.timeout.connect(_on_heal_delay_timeout)
	add_child(heal_delay_timer)
	
	heal_tick_timer = Timer.new()
	heal_tick_timer.wait_time = heal_interval
	heal_tick_timer.timeout.connect(_on_heal_tick_timeout)
	add_child(heal_tick_timer)

func take_damage(amount: int):
	if is_dead or is_hurt:
		return
		
	# Cancel attack state so we don't get stuck!
	is_attacking = false 
	
	heal_delay_timer.stop()
	heal_tick_timer.stop()
		
	current_health -= amount
	print("Player Health: ", current_health)
	health_changed.emit(current_health)
	
	if current_health <= 0:
		die()
	else:
		is_hurt = true
		sprite.play("hurt")
		velocity.y = -150
		heal_delay_timer.start()
		apply_hit_stop()

func apply_hit_stop():
	Engine.time_scale = 0.0
	await get_tree().create_timer(hit_stop_duration, true, false, true).timeout
	Engine.time_scale = 1.0

func _on_heal_delay_timeout():
	if not is_dead and current_health < max_health:
		heal_tick_timer.start()

func _on_heal_tick_timeout():
	if is_dead:
		heal_tick_timer.stop()
		return
		
	if current_health < max_health:
		current_health += 1
		print("Player Healed! Health: ", current_health)
		health_changed.emit(current_health)
		
	if current_health >= max_health:
		heal_tick_timer.stop()

func die():
	is_dead = true
	sprite.play("die")
	player_died.emit()
	
	heal_delay_timer.stop()
	heal_tick_timer.stop()
	
	col_right.set_deferred("disabled", true)
	col_left.set_deferred("disabled", true)
	
	# Wait for the death animation to completely finish!
	await sprite.animation_finished
	
	# Create the UI layer for the fade
	var canvas = CanvasLayer.new()
	canvas.layer = 100 
	add_child(canvas)
	
	# Create the black screen
	var black_screen = ColorRect.new()
	black_screen.color = Color(0, 0, 0, 0) 
	black_screen.set_anchors_preset(Control.PRESET_FULL_RECT) # Perfectly cover the screen
	canvas.add_child(black_screen)
	
	# Fade and restart
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, 1.0) 
	tween.tween_callback(get_tree().reload_current_scene) 

func _on_sprite_animation_finished():
	if sprite.animation == "attack":
		is_attacking = false
	elif sprite.animation == "hurt":
		is_hurt = false 

# --- FLIPPING HELPER ---
func set_facing_left(is_left: bool):
	sprite.flip_h = is_left
	
	if is_left:
		bullet_spawn_point.position.x = -abs(bullet_spawn_point.position.x)
		col_right.set_deferred("disabled", true)
		col_left.set_deferred("disabled", false)
	else:
		bullet_spawn_point.position.x = abs(bullet_spawn_point.position.x)
		col_right.set_deferred("disabled", false)
		col_left.set_deferred("disabled", true)

# --- ATTACK LOGIC ---
func perform_attack():
	if aim_at_mouse:
		var mouse_pos = get_global_mouse_position()
		set_facing_left(mouse_pos.x < global_position.x)
			
	is_attacking = true
	attacked.emit()
	sprite.frame = 0
	sprite.play("attack")

func _on_sprite_frame_changed():
	if sprite.animation == "attack" and sprite.frame == 5:
		spawn_bullet()

func spawn_bullet():
	if bullet_scene:
		var new_bullet = bullet_scene.instantiate()
		new_bullet.global_position = bullet_spawn_point.global_position
		
		var facing_dir = Vector2.LEFT if sprite.flip_h else Vector2.RIGHT
		new_bullet.current_dir = facing_dir
		
		if aim_at_mouse:
			var current_mouse_pos = get_global_mouse_position()
			new_bullet.target_dir = bullet_spawn_point.global_position.direction_to(current_mouse_pos)
		else:
			new_bullet.target_dir = facing_dir 
		
		get_tree().current_scene.add_child(new_bullet)

# --- ANIMATION HANDLING ---
func _handle_animations(direction: float):
	if is_attacking or is_hurt or is_dead:
		return 
		
	if direction != 0:
		set_facing_left(direction < 0)
		
	if is_feet_on_ground():
		if abs(velocity.x) > 22:
			sprite.play("walk")
		else:
			sprite.play("still")
	else:
		sprite.play("jump")

# --- CORE LOGIC (Timers, Jumps, Gravity) ---
func _handle_timers_and_ground_state():
	if is_coyote_timer_running() or current_jump_type == JumpType.NONE:
		jumps_left = max_jump_amount
		
	if is_feet_on_ground() and current_jump_type == JumpType.NONE:
		start_coyote_timer()
		
	if not _was_on_ground and is_feet_on_ground():
		current_jump_type = JumpType.NONE
		if is_jump_buffer_timer_running() and not can_hold_jump: 
			jump()
		hit_ground.emit()

func can_ground_jump() -> bool:
	return (jumps_left > 0 and current_jump_type == JumpType.NONE) or is_coyote_timer_running()

func can_double_jump() -> bool:
	if jumps_left <= 1 and jumps_left == max_jump_amount: return false
	return jumps_left > 0 and not is_feet_on_ground() and coyote_timer.is_stopped()

func is_feet_on_ground() -> bool:
	return (is_on_floor() and default_gravity >= 0) or (is_on_ceiling() and default_gravity <= 0)

func jump():
	if can_double_jump():
		if jumps_left == max_jump_amount: jumps_left -= 1
		velocity.y = -double_jump_velocity
		current_jump_type = JumpType.AIR
		jumped.emit(false)
	else:
		velocity.y = -jump_velocity
		current_jump_type = JumpType.GROUND
		coyote_timer.stop()
		jumped.emit(true)
	jumps_left -= 1

func apply_gravity_multipliers_to(gravity: float) -> float:
	if velocity.y * sign(default_gravity) > 0: 
		gravity *= falling_gravity_multiplier
	elif velocity.y * sign(default_gravity) < 0 and not holding_jump and current_jump_type != JumpType.AIR:
		gravity *= release_gravity_multiplier 
	return gravity

func _setup_timers():
	if coyote_time > 0:
		add_child(coyote_timer)
		coyote_timer.wait_time = coyote_time
		coyote_timer.one_shot = true
	if jump_buffer > 0:
		add_child(jump_buffer_timer)
		jump_buffer_timer.wait_time = jump_buffer
		jump_buffer_timer.one_shot = true

func _calculate_jump_parameters():
	default_gravity = (2 * max_jump_height) / pow(jump_duration, 2)
	jump_velocity = (2 * max_jump_height) / jump_duration
	double_jump_velocity = sqrt(abs(2 * default_gravity * double_jump_height)) * sign(double_jump_height)
	release_gravity_multiplier = (pow(jump_velocity, 2) / (2 * min_jump_height)) / default_gravity

func start_coyote_timer():
	if coyote_time > 0: coyote_timer.start()

func start_jump_buffer_timer():
	if jump_buffer > 0: jump_buffer_timer.start()

func is_coyote_timer_running() -> bool:
	return coyote_time > 0 and not coyote_timer.is_stopped()

func is_jump_buffer_timer_running() -> bool:
	return jump_buffer > 0 and not jump_buffer_timer.is_stopped()
