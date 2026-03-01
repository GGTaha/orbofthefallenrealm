extends StaticBody2D

# --- STATS ---
@export var max_health: int = 20
@export var phase_2_threshold: int = 10 

# --- ELEVATION SETTINGS ---
@export var phase_2_rise_amount: float = 50.0 
@export var rise_duration: float = 1.0 

# --- HIT STOP SETTINGS ---
@export var hit_stop_duration: float = 0.1 

# --- ATTACK SETTINGS ---
@export_group("Attacks")
@export var bullet_scene: PackedScene
@export var laser_scene: PackedScene
@export var attack_cooldown: float = 2.5 
@export var laser_chance_percent: float = 30.0 
@export var attack_spawn_offset_x: float = -100.0 

# --- CINEMATICS ---
@export_group("Cinematics")
@export var cutscene_scene: PackedScene # Drop your ending cutscene here!

var current_health: int
var current_phase: int = 1
var is_invulnerable: bool = false 
var is_dead: bool = false

var player: Node2D
var attack_timer: Timer

@onready var sprite = $AnimatedSprite2D
@onready var col_phase1 = $CollisionPhase1
@onready var col_phase2 = $CollisionPhase2

# Added the signal so the health bar works!
signal health_changed(new_health: int)

func _ready():
	add_to_group("enemy") 
	current_health = max_health
	
	col_phase1.disabled = false
	col_phase2.disabled = true
	
	sprite.play("idle_1")
	sprite.animation_finished.connect(_on_animation_finished)
	
	player = get_tree().get_first_node_in_group("player")
	
	attack_timer = Timer.new()
	attack_timer.wait_time = attack_cooldown
	attack_timer.autostart = true
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	add_child(attack_timer)

# --- ATTACK MANAGER ---
func _on_attack_timer_timeout():
	if is_dead or is_invulnerable or player == null:
		return
		
	var roll = randf_range(0.0, 100.0)
	
	if roll < laser_chance_percent:
		spawn_attack(laser_scene)
	else:
		spawn_attack(bullet_scene)

func spawn_attack(attack_scene: PackedScene):
	if attack_scene == null:
		print("Warning: Attack scene not assigned in Boss Inspector!")
		return
		
	var attack = attack_scene.instantiate()
	var spawn_x = global_position.x + attack_spawn_offset_x
	var spawn_y = player.global_position.y
	
	attack.global_position = Vector2(spawn_x, spawn_y)
	get_tree().current_scene.add_child(attack)

# --- DAMAGE & PHASES ---
func take_damage(amount: int):
	if is_invulnerable or is_dead:
		return
		
	is_invulnerable = true 
	current_health -= amount
	print("Boss Health: ", current_health)
	
	health_changed.emit(current_health)
	
	set_flash(1.0)
	await apply_hit_stop()
	set_flash(0.0)
	
	if current_health <= 0:
		die()
	elif current_health <= phase_2_threshold and current_phase == 1:
		start_transformation()
	else:
		is_invulnerable = false 

func apply_hit_stop():
	Engine.time_scale = 0.0
	await get_tree().create_timer(hit_stop_duration, true, false, true).timeout
	Engine.time_scale = 1.0

func set_flash(value: float):
	var mat = sprite.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("flash_amount", value)

func start_transformation():
	current_phase = 2
	is_invulnerable = true 
	attack_timer.stop() 
	
	sprite.play("transform")
	
	var tween = create_tween()
	var target_y = global_position.y - phase_2_rise_amount
	tween.tween_property(self, "global_position:y", target_y, rise_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func die():
	is_dead = true
	is_invulnerable = true
	attack_timer.stop()
	
	col_phase1.set_deferred("disabled", true)
	col_phase2.set_deferred("disabled", true)
	
	sprite.play("die") 
	
func _on_animation_finished():
	if sprite.animation == "transform":
		is_invulnerable = false
		sprite.play("idle_2")
		
		col_phase1.set_deferred("disabled", true)
		col_phase2.set_deferred("disabled", false)
		
		attack_timer.wait_time = attack_cooldown * 0.7 
		attack_timer.start()
		
	elif sprite.animation == "die":
		# --- FADE TO BLACK AND CHANGE SCENE ---
		var canvas = CanvasLayer.new()
		canvas.layer = 100 
		add_child(canvas)
		
		var black_screen = ColorRect.new()
		black_screen.color = Color(0, 0, 0, 0) 
		black_screen.set_anchors_preset(Control.PRESET_FULL_RECT) 
		canvas.add_child(black_screen)
		
		var tween = create_tween()
		
		# Boss deaths should feel dramatic, so let's make the fade take 1.5 seconds!
		tween.tween_property(black_screen, "color:a", 1.0, 1.5) 
		
		if cutscene_scene:
			# If you assigned a cutscene, load it!
			tween.tween_callback(func(): get_tree().change_scene_to_packed(cutscene_scene))
		else:
			# If you forgot to assign one, just delete the boss so the game doesn't crash
			tween.tween_callback(queue_free)
