extends Area2D

@export var speed: float = 500.0
@export var curve_speed: float = 8.0 

var current_dir: Vector2 = Vector2.ZERO 
var target_dir: Vector2 = Vector2.ZERO  
var has_hit: bool = false 

@onready var sprite = $AnimatedSprite2D

func _ready():
	sprite.play("fly")
	rotation = current_dir.angle()
	
	# Connect signal to know when the hit animation is done
	sprite.animation_finished.connect(_on_animation_finished)

func _physics_process(delta: float):
	if has_hit:
		return
		
	var angle_diff = angle_difference(current_dir.angle(), target_dir.angle())
	
	if abs(angle_diff) > 0.01:
		var turn_step = sign(angle_diff) * min(abs(angle_diff), curve_speed * delta)
		current_dir = current_dir.rotated(turn_step)
		rotation = current_dir.angle()
		
	position += current_dir * speed * delta

func _on_body_entered(body: Node2D):
	if has_hit: return 
	
	has_hit = true
	sprite.play("hit") 
	print("hit")
	# Detect what we hit
	if body is TileMap or body is TileMapLayer:
		print("Hit the cave walls!")
	elif body.is_in_group("enemy"):
		print("Hit an enemy named: ", body.name)
		if body.has_method("take_damage"):
			body.take_damage(1) 
	else:
		print(body.name)

func _on_animation_finished():
	if sprite.animation == "hit":
		queue_free()
