extends Node2D
## Composition only: world, existing player and a separate blockout notice.

func _ready() -> void:
    var anchors: Dictionary[StringName, Marker2D] = $CampusWorld.get_location_anchors()
    $Player.global_position = anchors[&"blockout_arrival"].global_position
    $CampusWorld.configure_camera($Player/Camera2D)
    $BlockoutHUD/CampusMap.configure($CampusWorld, $Player)
