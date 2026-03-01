extends Area2D

@export var damage: int = 1
@export var max_length: float = 800.0 
@export var charge_time: float = 0.4 # How long the ball's charge animation takes
@export var telegraph_time: float = 0.8 # How long it takes the warning beam to stretch
@export var blast_duration: float = 0.4 # How long the deadly laser stays on screen

@onready var ball = $BallSprite
@onready var beam = $BeamSprite
@onready var hitbox = $CollisionShape2D

func _ready():
	# 1. Start with the beam hidden (X scale = 0) and hitbox disabled
	beam.scale = Vector2(0, 1) # Keep Y at 1 so your art's natural thickness is preserved
	hitbox.disabled = true
	
	body_entered.connect(_on_body_entered)
	
	# Start the sequence!
	charge_ball()

func charge_ball():
	# 1. BallCharge
	ball.play("charge")
	
	# Wait for the charge animation to finish before blasting
	var tween = create_tween()
	tween.tween_interval(charge_time) 
	tween.tween_callback(blast_ball)

func blast_ball():
	# 2. BallBlast
	ball.play("blast")
	
	# Move straight into the beam warning
	fire_telegraph()

func fire_telegraph():
	# 3. BeamWarning & Extends
	beam.play("warning")
	
	# Calculate exactly how far to stretch it
	var frame_texture = beam.sprite_frames.get_frame_texture("warning", 0)
	var stretch_amount = max_length / frame_texture.get_width()
	
	var tween = create_tween()
	# Slowly stretch the X scale to the left (-stretch_amount) over the telegraph duration
	tween.tween_property(beam, "scale:x", -stretch_amount, telegraph_time)
	
	# Once it fully stretches out, trigger the blast!
	tween.tween_callback(fire_blast)

func fire_blast():
	# 4. BeamExpands (Blast)
	beam.play("blast")
	
	# Turn on the hitbox and stretch it to perfectly match the beam
	hitbox.shape.size.x = max_length
	hitbox.position.x = -max_length / 2.0 
	hitbox.set_deferred("disabled", false)
	
	var tween = create_tween()
	# Keep the deadly laser on screen for a moment
	tween.tween_interval(blast_duration)
	
	# Then move to the fade out
	tween.tween_callback(fade_out)

func fade_out():
	# 5. Fade Out
	hitbox.set_deferred("disabled", true) 
	
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.2) 
	tween.tween_callback(queue_free) 

func _on_body_entered(body: Node2D):
	if body.name == "Player" or body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage)
