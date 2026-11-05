extends Control

var result_dict : Dictionary
@onready var percentage_bar: TextureProgressBar = %TextureProgressBar
@onready var total_label: Label = %TotalLabel
@onready var rating_label: Label = %RatingLabel
@onready var player_label: Label = %PlayerLabel

var score : float
var total : float

func _ready() -> void:
	button_connect()
	result_dict = QuizManager.get_result()
	
	if result_dict == {}:
		return
	
	score = result_dict["score"]
	total = result_dict["total"]
	
	var the_percentage_value : float = (float(score) / total) * 100.0
	update_bar(the_percentage_value, 3.0)
	
	total_label.text = "Score: %s / %d" % [str(snappedf(score, 0.01)), total]
	rating_label.text = get_quiz_rating(the_percentage_value)
	
	if result_dict.get("studentUsername"):
		player_label.show()
		player_label.text = "By %s" %[result_dict.get("studentUsername")]

var tween: Tween

func update_bar(target_value: float, duration: float = 0.5) -> void:
	# 1. Stop the previous tween if it's currently running
	if tween and tween.is_valid():
		tween.kill()
		
	# 2. Create a new tween
	tween = create_tween()
	
	# 3. Animate the 'value' property to the new target
	tween.tween_property(percentage_bar, "value", target_value, duration)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)

func get_quiz_rating(percentage: float) -> String:
	percentage = clamp(percentage, 0.0, 100.0)
	
	if percentage < 50.0:
		return "Failed"
	elif percentage < 65.0:
		return "Passed"
	elif percentage < 85.0:
		return "Good"
	else:
		return "Excellent"

@onready var return_button: Button = %ReturnButton
@onready var review_button: Button = %ReviewButton
func button_connect():
	return_button.pressed.connect(SceneTransition.change_scene_to_packed.bind(Global.QUIZ_MAIN))
	review_button.pressed.connect(Review_Result)

func Review_Result():
	OS.shell_open("https://chronicles-of-malaya.web.app/#/result?resultId=%s" % result_dict.get("resultId", ""))
