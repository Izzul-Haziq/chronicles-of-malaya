@tool
class_name StoryObjective
extends Resource

## One thing the player must do inside a Beat — editable in the Inspector.
##
## Objectives are ORDER-FREE: any objective in the current chapter can be reported
## at any time, so talking to an NPC "too early" records progress instead of being
## dropped. A Beat completes when every `required` objective is satisfied.
##
## NOTE: `have` is deliberately NOT @export. Exported values are written back into
## the .tres when the resource is saved; runtime progress must never leak into the
## authored file (and it is saved separately, in user://progress.cfg).

## Unique inside the chapter. Used as the save key — never rename after release.
@export var id: String = ""

## Shown in the HUD line. Keep it short; it sits in a corner.
@export var text: String = ""

## The string passed to MissionManager.report_progress("...").
@export var target_id: String = ""

## How many times the target must fire. 1 for a talk, N for "collect 3 herbs".
@export var required_amount: int = 1

## false = optional content: tracked and displayed, never gates the Beat.
@export var required: bool = true

## Runtime progress. Not exported, so it never lands in the .tres.
var have: int = 0


func is_satisfied() -> bool:
	return have >= maxi(required_amount, 1)
