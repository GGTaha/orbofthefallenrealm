extends TextureProgressBar # Change this to TextureProgressBar if you are using that node!

@export var player: CharacterBody2D

func _ready():
	if player:
		# Set the bar's max and starting limits based on the player's stats
		max_value = player.max_health
		value = player.current_health
		
		# Listen for the player taking damage or healing
		player.health_changed.connect(_update_health)

func _update_health(new_health: int):
	# Update the bar's visual fill
	value = new_health
