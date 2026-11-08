extends RefCounted
## One copy of the game's grade thresholds.
##
## The website mirrors these in data.js -> gradeFor() (Failed < 50, Passed 50-64,
## Good 65-84, Excellent 85+). If you change a number here, change it there too,
## or the game and the dashboard will disagree about the same attempt.
##
## Used through a preload const rather than a global class_name so a fresh
## checkout compiles without the editor having rebuilt its class cache:
##     const GradeUtil = preload("res://Script/grade.gd")


## Score as a percentage, or -1.0 when the result has no usable total
## (older documents were written without one).
static func percentile(score, total) -> float:
	var s := 0.0
	var t := 0.0
	if typeof(score) == TYPE_FLOAT or typeof(score) == TYPE_INT:
		s = float(score)
	if typeof(total) == TYPE_FLOAT or typeof(total) == TYPE_INT:
		t = float(total)
	if t <= 0.0:
		return -1.0
	return clampf(s / t * 100.0, 0.0, 100.0)


## The grade word for a percentage. "—" means "unknown", not "failed".
static func label_for(percent: float) -> String:
	if percent < 0.0:
		return "—"
	if percent < 50.0:
		return "Failed"
	if percent < 65.0:
		return "Passed"
	if percent < 85.0:
		return "Good"
	return "Excellent"


## True when a percentage should be shown at all.
static func has_percent(percent: float) -> bool:
	return percent >= 0.0


## 4.0 -> "4", 3.5 -> "3.5" (partial credit produces fractional scores).
static func number_text(value) -> String:
	if typeof(value) == TYPE_FLOAT and is_equal_approx(float(value), roundf(float(value))):
		return str(int(round(float(value))))
	if typeof(value) == TYPE_INT:
		return str(value)
	return str(value)