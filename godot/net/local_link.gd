class_name LocalLink
extends Link
## The host playing on their own machine: same messages, same bytes, no socket. `sink` puts a message straight into the sim thread's inbox, the server fills `to_client`.
## Messages still travel as bytes, so the sim thread and the scene never share an array by accident.

var sink: Callable                    # func(m: Dictionary)
var to_client: Array[PackedByteArray] = []

func _init() -> void:
	local = true
	state = OPEN

func send(m: Dictionary) -> void:
	if state == OPEN and sink.is_valid():
		sink.call(m.duplicate(true))

func poll() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: PackedByteArray in to_client:
		var m: Dictionary = Protocol.decode_server(b)
		if not m.is_empty():
			out.append(m)
	to_client.clear()
	return out

func close() -> void:
	state = CLOSED
