extends Control

@export var name_id: LineEdit
@export var Port: LineEdit 
@export var Ip: LineEdit 
@export var play: Button
@export var options: Button
@export var quit: Button
@export var map_selector: GDScript

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	Online.relay_failed.connect(_on_connection_failed, CONNECT_DEFERRED)


# Called every frame. 'delta' is the elapsed time since the previous frame.
@warning_ignore("unused_parameter")
func _process(delta: float) -> void:
	pass


func _on_play_pressed() -> void:
	Online.name_id = name_id.text
	play.disabled = true
	if Ip.text.is_empty():
		await Online.host()
		get_tree().change_scene_to_file("res://scenes/map_selector.tscn")
	else:
		Online.join(Ip.text.strip_edges())

func _on_connected() -> void:
	get_tree().change_scene_to_file("res://scenes/map_selector.tscn")

func _on_connection_failed() -> void:
	multiplayer.multiplayer_peer = null
	play.disabled = false
	print("Could not connect")

func _on_options_pressed() -> void:
	print("todavia no hay nada manolo")


func _on_quit_pressed() -> void:
	get_tree().quit()
