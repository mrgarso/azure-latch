extends Node
#online autoload

signal relay_failed

var players := {}

const RELAY := "us-east.nodetunnel.io:8080"
const APP_ID := "m7gaibzw7as2o4g"

var peer: NodeTunnelPeer
var room_id := ""
var ping_ms := 0

func _ready() -> void:
	var t := Timer.new()
	t.wait_time = 1.0
	t.timeout.connect(_send_ping)
	add_child(t)
	t.start()
	multiplayer.peer_connected.connect(_on_peer_connected)

func _send_ping() -> void:
	if not multiplayer.is_server() and multiplayer.get_peers().has(1):
		_ping.rpc_id(1, Time.get_ticks_msec())

@rpc("any_peer", "call_remote", "unreliable")
func _ping(sent: int) -> void:
	_pong.rpc_id(multiplayer.get_remote_sender_id(), sent)

@rpc("any_peer", "call_remote", "unreliable")
func _pong(sent: int) -> void:
	ping_ms = Time.get_ticks_msec() - sent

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
	if current_map != "":
		get_tree().change_scene_to_file(current_map)
	peer.join_room(code)

func _on_peer_connected(id: int) -> void:
	print("Player joined: ", id)
	if multiplayer.is_server() and current_map != "":
		load_map.rpc_id(id, current_map)

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)
