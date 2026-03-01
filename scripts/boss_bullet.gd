extends Area2D

@export var speed: float = 600.0
@export var damage: int = 1
@export var charge_time: float = 0.8 # How long it warns the player before shooting

var is_flying: bool = false
var has_hit: bool = false
var direction: Vector2 = Vector2.LEFT # Shoots left by default

@onready var sprite = $AnimatedSprite2D
@onready var charge_timer = $Timer

func _ready():
	# 1. Start the charge up sequence
	sprite.play("charge")
	
	# Configure and start the timer
	charge_timer.wait_time = charge_time
	charge_timer.one_shot = true
	charge_timer.start()
	
	# Connect signals via code
	charge_timer.timeout.connect(_on_charge_timeout)
	sprite.animation_finished.connect(_on_animation_finished)
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float):
	# 3. Only move IF the charge timer finished and we haven't hit anything yet
	if is_flying and not has_hit:
		position += direction * speed * delta

func _on_charge_timeout():
	# 2. Timer finished! Start moving and play the flying animation
	is_flying = true
	sprite.play("fly")

func _on_body_entered(body: Node2D):
	if has_hit: return
	
	# Detect what we hit
	if body is TileMap or body is TileMapLayer:
		trigger_impact()
	elif body.name == "Player" or body.is_in_group("player"): # Assuming player is named "Player"
		if body.has_method("take_damage"):
			body.take_damage(damage)
		trigger_impact()

func trigger_impact():
	# 4. Stop moving and play the explosion
	has_hit = true
	is_flying = false
	sprite.play("hit")

func _on_animation_finished():
	# 5. Delete from memory once the explosion finishes
	if sprite.animation == "hit":
		queue_free()
