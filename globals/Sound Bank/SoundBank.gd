extends Node

#Store sound effects here...
var sfx_dict : Dictionary = {
	#Sun Stuff
	"flare_attack" : preload("uid://dnjw5hnt8ui7i"),
	"flare_warning" : preload("uid://hkwd0ba52k2"),
	
	"laser_attack" : preload("uid://blwlm8vr76dnn"),
	"laser_charge" : preload("uid://b3g1kyxjd0g14"),
	
	"sun_collapse" : preload("uid://boir8cr5f3t3t"),
	"sun_danger" : preload("uid://do7fhm1f8aiju"),
	"supernova" : preload("uid://jh7dtusmdb2v"),
	
	#Player Stuff
	"player_gameover" : preload("uid://dr3c2d3ax1wwe"),
	"player_hit" : preload("uid://bfvartbw3u1dt"),
	"player_regen" : preload("uid://dwj0slba5ot18"),
	
	#Asteroids/Comets/Shrapnel
	"rock1" : preload("uid://cw01myvwduc2h"),
	"rock2" : preload("uid://g8aqydl18uog"),
	"rock3" : preload("uid://neipxek4h5k0"),
	
	#UI Stuff
	"ui_close" : preload("uid://dska8ccr0yjg8"),
	"ui_interact1" : preload("uid://ci30xapvqcy3b"),
	"ui_interact2" : preload("uid://bshr6g1b55jc8"),
	"ui_open" : preload("uid://bkwsi2grtalq"),
	"ui_play" : preload("uid://hldydu11vq1r"),
	"ui_reset" : preload("uid://bniun1nmx1phs")
}

#Here is an example:
#"swing_sword": preload("res://audio/sfx/swing.ogg"),
#"jump": preload("res://audio/sfx/jump.ogg"),
#"slide_friction": preload("res://audio/sfx/friction.wav")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func play_sfx(sfx_name : String, spawn_pos : Vector2 = Vector2.ZERO, rand_low_range : float = 0.7, rand_high_range : float = 1.2, max_dist : float = 4096, volume_db : float = 0.0) -> void:
	#Check if sound exists
	if not sfx_dict.has(sfx_name):
		push_error("GameManager: SFX '" + sfx_name + "' not found in dictionary.")
		return
		
	#Create an audio player
	var sfx_player = AudioStreamPlayer2D.new()
	
	#Give it the specific sound from the dictionary and set its position
	sfx_player.stream = sfx_dict[sfx_name]
	sfx_player.global_position = spawn_pos
	sfx_player.volume_db = volume_db
	sfx_player.pitch_scale = randf_range(rand_low_range, rand_high_range) #Change these values for more variation of the sounds
	sfx_player.bus = "SFX"
	sfx_player.max_distance = max_dist
	
	#Add it to the Game, play it, and queue_free when done
	add_child(sfx_player)
	sfx_player.finished.connect(sfx_player.queue_free)
	sfx_player.play()
