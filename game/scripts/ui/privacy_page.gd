class_name PrivacyPage
extends RefCounted
## The public privacy page (PD-100; game/web/privacy.html, which deploy/build.sh puts beside the Web build).

const URL := "https://uiters.vinci-048.tech/privacy.html"


static func open() -> void:
	OS.shell_open(URL)
