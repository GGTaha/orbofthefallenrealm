extends TextureProgressBar # Or TextureProgressBar if you are using that!

@export var boss: StaticBody2D # This looks for the boss instead of the player

func _ready():
	if boss:
		# Set the bar's max and starting limits based on the boss's stats
		max_value = boss.max_health
		value = boss.current_health
		
		# Listen for the boss taking damage
		boss.health_changed.connect(_update_health)

func _update_health(new_health: int):
	# Update the bar's visual fill
	value = new_health
