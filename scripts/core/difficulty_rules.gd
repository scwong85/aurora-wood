class_name DifficultyRules
extends Resource
## Every rule that differs between Relaxed, Classic and Hardcore.
## Combat, death, scroll and save systems read this and never branch on the mode name.

@export var id: String = "relaxed"
@export var display_name: String = "Relaxed"
@export_multiline var description: String = ""
@export_range(0.0, 1.0) var death_exp_loss: float = 0.0
@export var death_drops_item: bool = false
@export var scrolls_can_destroy: bool = false
@export_enum("npc", "tonic", "none") var respec: String = "npc"
@export var single_slot: bool = false
@export var allows_permadeath: bool = false
@export var charm_drop_multiplier: float = 1.0

const IDS: Array[String] = ["relaxed", "classic", "hardcore"]


static func load_mode(mode: String) -> DifficultyRules:
	var key: String = mode if mode in IDS else "relaxed"
	return load("res://data/difficulty/%s.tres" % key)
