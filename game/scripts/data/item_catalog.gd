class_name ItemCatalog
extends Resource
## Single read-only list of every ItemDefinition known to both the client GameplayRoot and the authoritative NetServer
## (PD-079), eliminating manual list duplication between game.tscn and server_main.tscn.

@export var items: Array[ItemDefinition] = []
