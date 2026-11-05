extends Control
## Preview-only glue for scenes/tests/gallery/dialogue_preview.tscn; the sample lines live in the scene.
## Each sample plays conversations[i] through a real DialogueRunner. The scene sets the boxes to show
## text at once with a steady marker, so the page is static and needs no input.

@export var samples: Array[Control] = []
@export var conversations: Array[DialogueData] = []


func _ready() -> void:
	for i in samples.size():
		var runner := DialogueRunner.new()
		(samples[i] as DialogueBox).bind(runner)
		runner.start(conversations[i], &"preview")
