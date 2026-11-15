@tool
class_name StoryBook
extends Resource

## Root of the whole story. MissionManager loads it from a fixed path:
##
##     const STORY_PATH := "res://data/story.tres"
##
## A fixed const, not an @export, because autoloads have no Inspector — an export
## on the manager could never be filled in.

@export var title: String = "Chronicles of Malaya"
@export var chapters: Array[StoryChapter] = []


func chapter_by_id(chapter_id: String):
	for c in chapters:
		if c != null and c.id == chapter_id:
			return c
	return null


func chapter_index(chapter_id: String):
	for i in chapters.size():
		if chapters[i] != null and chapters[i].id == chapter_id:
			return i
	return -1


func first_chapter():
	return chapters[0] if not chapters.is_empty() else null
