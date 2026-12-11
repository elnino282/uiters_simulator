class_name CreditsPage
extends RefCounted
## The public credits and licences page (audit LEGAL-01; game/web/credits.html, which deploy/build.sh puts beside the
## Web build): Godot, the fonts, the music and the sounds.

const URL := "https://uiters.vinci-048.tech/credits.html"


static func open() -> void:
	OS.shell_open(URL)
