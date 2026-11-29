class_name Zone
extends RefCounted

# Zone data: port of the JS build's zone definitions (MVP: zone 0 + one interior).
static var DATA := {
	"mist_gate": {
		"name": "MIST GATE", "w": 9600, "sky_top": "#2a1e3e", "sky_bot": "#0c0814",
		"floor": "#1c1426", "floor_edge": "#2e2040", "tint": Color(1,1,1,1),
		"hill_amp": 60.0, "hill_freq": 0.0016, "seed": 3.0,
		"bg": [["res://assets/z0_3.png",0.12],["res://assets/z0_2.png",0.3]],
		"music": "res://assets/audio/bgm_light1.ogg",
		"enemies": [["bat",1400],["hound",2100],["bat",2900],["skull",3600],["hound",4500],["bat",5400],["skull",6300],["hound",7200],["bat",8100]],
		"chests": [3300, 6900],
		"doors": [{"x": 5050.0, "to": "sanctum_hall"}],
		"decor": true
	},
	"sanctum_hall": {
		"name": "SANCTUM HALL", "w": 3600, "sky_top": "#1a1026", "sky_bot": "#0a0612",
		"floor": "#241a30", "floor_edge": "#382a48", "tint": Color(0.9,0.8,1.05,1),
		"hill_amp": 14.0, "hill_freq": 0.004, "seed": 11.0,
		"bg": [["res://assets/z1_4.png",0.2]],
		"music": "res://assets/audio/bgm_amb2.ogg",
		"enemies": [["skull",700],["ewiz",1500],["skull",2300],["ewiz",3000]],
		"chests": [1800],
		"doors": [{"x": 140.0, "to": ""}, {"x": 3440.0, "to": "exit_far"}],
		"decor": true
	},
}

static func floor_y(zid: String, x: float) -> float:
	var z: Dictionary = DATA[zid]
	var base := 560.0
	var amp: float = z.hill_amp
	var freq: float = z.hill_freq
	var seed: float = z.seed
	return base - amp * sin(x * freq + seed) - amp * 0.4 * sin(x * freq * 2.7 + seed * 2.0)
