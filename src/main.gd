class_name Main
extends Node
## Boot scene. Placeholder until the first prototype milestone lands.
##
## Command-line evidence args (after `--`) let a cloud capture put the game in a
## known state deterministically, e.g. `-- --evidence-title`. See
## production/qa/README.md for the capture command.

const TITLE := "OpenTower"

@onready var _title_label: Label = %TitleLabel


func _ready() -> void:
	_title_label.text = TITLE
	var args := OS.get_cmdline_user_args()
	if args.has("--evidence-title"):
		print("[evidence] title screen")


## Returns the user args that start with `--evidence-`, for captures and tests.
static func evidence_args(args: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for a in args:
		if a.begins_with("--evidence-"):
			out.append(a)
	return out
