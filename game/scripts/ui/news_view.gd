class_name NewsView
extends SignView
## The campus notice boards read up close (PX-31): a paper with a few lines of news, each a heading and what is true now.
## Opens and closes like a sign. A view only: NewsWiring gathers the lines.


## Opens with `lines` ({title, text}); while open it shows the new ones in place.
func show_news(lines: Array[Dictionary]) -> void:
	var rows := %Rows as VBoxContainer
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for line in lines:
		for part: Array in [[line.title, &"UiSection"], [line.text, &"UiMetaLabel"]]:
			var label := Label.new()
			label.text = part[0]
			label.theme_type_variation = part[1]
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rows.add_child(label)
	if not visible:
		show()
		opened.emit()
