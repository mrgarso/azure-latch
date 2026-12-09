extends Node
#online autoload

signal relay_failed

var myself: Player = null
var name_id := ""
var players := {}

const RELAY := "us-east.nodetunnel.io:8080"
const APP_ID := "m7gaibzw7as2o4g"

var peer: NodeTunnelPeer
var room_id := ""

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)

func _connect_relay() -> void:
	peer = NodeTunnelPeer.new()
	peer.error.connect(func(msg):
		push_error("NodeTunnel: ", msg)
		relay_failed.emit())
	peer.connect_to_relay(RELAY, APP_ID)
	multiplayer.multiplayer_peer = peer
	await peer.authenticated

func host() -> void:
	await _connect_relay()
	peer.host_room(true, "My Room")
	await peer.room_connected
	room_id = peer.room_id
	DisplayServer.clipboard_set(room_id)
	print("Room code: ", room_id)

var current_map := ""
@rpc("authority", "call_local", "reliable")
func load_map(path: String) -> void:
	current_map = path
	get_tree().change_scene_to_file(path)

func join(code: String) -> void:
	await _connect_relay()
	peer.join_room(code)

func _on_peer_connected(id: int) -> void:
	print("Player joined: ", id)
	if multiplayer.is_server() and current_map != "":
		load_map.rpc_id(id, current_map)

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)
