extends Node2D # Change this to 'Control' if your root node is a Control node

@export var main_menu_scene: PackedScene 
@export var fade_duration: float = 1.5 

@onready var video_player = $VideoStreamPlayer 

func _ready():
	# 1. Connect the video's 'finished' signal
	pass
	# 2. Make sure the video actually starts playing!


func _on_video_stream_player_finished() -> void:
		# 3. Create the UI layer for the fade
	var canvas = CanvasLayer.new()
	canvas.layer = 100 
	add_child(canvas)
	
	# 4. Create the black rectangle
	var black_screen = ColorRect.new()
	black_screen.color = Color(0, 0, 0, 0) # Start completely transparent
	black_screen.set_anchors_preset(Control.PRESET_FULL_RECT) # Perfectly cover the window
	canvas.add_child(black_screen)
	
	# 5. Animate the fade, then go to the menu
	var tween = create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, fade_duration) 
	
	if main_menu_scene:
		# Change the scene once the tween finishes
		tween.tween_callback(func(): get_tree().change_scene_to_packed(main_menu_scene))
	else:
		print("Error: You forgot to assign the Main Menu scene in the Inspector!")
