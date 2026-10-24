# mission.gd
class_name Mission
extends Resource

@export var id: String
@export var title: String
@export var objective_text: String = "Collect herbs"
@export var target_id: String = "herb"
@export var required_amount: int = 1
@export var reward_xp: int = 0
