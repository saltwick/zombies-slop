extends Node
## Lives under DevHost, across menus, room changes and reconnects. Only an explorer response or a disk receipt retires a note.
const Feedback := preload("res://ui/dev/dev_feedback.gd")
const Store := preload("res://ui/dev/feedback_store.gd")
const Relay := preload("res://net/feedback_relay.gd")
const Auth := preload("res://net/owner_auth.gd")

var progress: String = ""
var _thread := Thread.new()
var _jobs: Array[Dictionary] = []
var _rendering: Array[Dictionary] = []
var _url: String
var _notes: Array = []
var _notify: Dictionary = {}
var _retired: Dictionary = {}
const Address := preload("res://net/online_address.gd")
var _direct := ""
var _check_at := 0
var _retry_after: Dictionary = {}
var _uploading: bool
var _done: int = 0
var _failed: int = 0
var _session: NetClient
var _listening: bool
var _receiver: String = ""
var _receiver_seat := -1
var _receiver_room := ""
var _nonce: PackedByteArray
var _out: Dictionary = {}
var _next: int = 0
var _incoming: Dictionary = {}
var _received: int = 0
var _signed: Dictionary = {}

func _ready() -> void:
	App.feedback_packet.connect(_packet)
	if DisplayServer.get_name() != "headless":
		_url = Feedback.normalise(Feedback.address())
	if not Args.has("server") and (DisplayServer.get_name() != "headless" or Args.has("scenario")):
		_direct = Address.note_url()
	if _url != "" or _direct != "":
		retry()

func _process(_dt: float) -> void:
	if _thread.is_started() and not _thread.is_alive():
		var result: Variant = _thread.wait_to_finish()
		var job: Dictionary = _jobs.pop_front()
		if job["after"].is_valid():
			job["after"].call(result)
	if not _thread.is_started() and not _jobs.is_empty():
		_thread.start(_jobs[0]["run"], Thread.PRIORITY_LOW)
	var tick := Time.get_ticks_msec()
	if tick >= _check_at and not Args.has("server") and (DisplayServer.get_name() != "headless" or Args.has("scenario")):
		_check_at = tick + 1000
		var direct := Address.note_url()
		if direct != _direct:
			_direct = direct
			_retry_after.clear()
			if _direct != "":
				retry()
		_upload()
	if not App.net or not App.net.in_game:
		_reset()
		return
	if App.net != _session:
		_reset()
		_session = App.net
	var listen: bool = _url.ends_with(Feedback.NOTE_DOOR) and Args.identity != null and App.net.verified and App.net.relay != null and App.net.relay.state == Link.OPEN
	if listen != _listening:
		_listening = listen
		App.send({"t": "feedback", "a": "listen", "on": listen})
	if _receiver != "":
		var relay := App.net.relay
		if not relay or relay.context() != _receiver_room or not relay.seats.has(_receiver_seat):
			_receiver = ""
			_out = {}
		elif relay.state == Link.OPEN and not relay.waiting:
			_send_piece(Time.get_ticks_msec())

func _reset() -> void:
	if _session == null:
		return
	_session = null
	_listening = false
	_receiver = ""
	_nonce.clear()
	_out = {}
	_incoming.clear()
	_received = 0
	_signed.clear()
	_next = 0

func _job(run: Callable, after: Callable = Callable()) -> void:
	_jobs.append({"run": run, "after": after})

func _exit_tree() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()
		_jobs.pop_front()
	for job: Dictionary in _jobs:
		_thread.start(job["run"])
		_thread.wait_to_finish()
	for pending: Dictionary in _rendering:
		_thread.start(Store.save.bind(pending["note"], pending["shot"], null))
		_thread.wait_to_finish()

func capture(n: Dictionary, shot: Image, canvas: Control = null) -> void:
	var marked: Image
	if canvas and not canvas.marks.is_empty():
		var view: SubViewport = canvas.render(self, shot.get_size())
		var pending := {"note": n, "shot": shot}
		_rendering.append(pending)
		await RenderingServer.frame_post_draw
		marked = view.get_texture().get_image()
		view.queue_free()
		_rendering.erase(pending)
	_job(Store.save.bind(n, shot, marked), _saved)

func _saved(n: Dictionary) -> void:
	if n.is_empty():
		get_parent().say(Data.text("feedback_failed"))
		return
	if _url != "" or _direct != "":
		_notify[n["id"]] = true
	_enqueue(n)
	if _url == "" and _direct == "":
		get_parent().say(Data.text("feedback_later" if _receiver == "" and Args.identity == null else "feedback_saved"))

func _enqueue(n: Dictionary) -> void:
	if _retired.has(n["id"]):
		return
	for other: Dictionary in _notes:
		if other["id"] == n["id"]:
			return
	_notes.append(n)
	_upload()

func retry() -> void:
	_job(Store.unsent, _loaded)

func _loaded(notes: Array) -> void:
	if not _uploading:
		_done = 0
		_failed = 0
	for n: Dictionary in notes:
		if _url != "" or not n.has("from"):
			_enqueue(n)
	_upload()
	_status()

func configure(url: String) -> void:
	_url = Feedback.normalise(url)
	if _url != "":
		retry()

func test() -> bool:
	var success: bool = await _post(_url, '{"test":true}'.to_utf8_buffer())
	if success:
		retry()
	return success

func _status() -> void:
	progress = "Sent %d. Waiting %d. Failed %d." % [_done, _notes.size(), _failed]

func _upload() -> void:
	if _uploading or not _out.is_empty() or (_url == "" and _direct == ""):
		return
	for n: Dictionary in _notes:
		if Time.get_ticks_msec() < _retry_after.get(n.id, 0):
			continue
		_uploading = true
		_status()
		if _direct != "" and not n.has("from"):
			_job(Store.report.bind(n, str(Settings.value("name"))), _prepared.bind(n, _direct, true))
		elif _url != "":
			_job(Store.body.bind(n, _url), _prepared.bind(n, _url, false))
		else:
			_uploading = false
			continue
		return

func _prepared(body: PackedByteArray, n: Dictionary, url: String, direct: bool) -> void:
	var current := Address.note_url() if direct else _url
	var success: bool = current == url and not body.is_empty() and await _post(url, body, direct)
	if not success and direct and _url != "":
		_job(Store.body.bind(n, _url), _prepared.bind(n, _url, false))
		return
	if success:
		_notes.erase(n)
		_retry_after.erase(n.id)
		_done += 1
		_retire(n)
	else:
		_retry_after[n.id] = Time.get_ticks_msec() + 60000
		_failed += 1
	if _notify.erase(n["id"]):
		get_parent().say(Data.text("feedback_sent" if success else "feedback_saved"))
	_uploading = false
	_status()
	_upload()

func _post(url: String, body: PackedByteArray, direct: bool = false) -> bool:
	var req := HTTPRequest.new()
	req.use_threads = true
	req.timeout = 10.0 if direct else 30.0
	req.max_redirects = 0
	req.accept_gzip = false
	req.body_size_limit = 1024 if direct else 65536
	add_child(req)
	var headers := PackedStringArray(["Content-Type: application/json", "X-Dead-Silly: feedback"])
	if direct and Args.identity != null:
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update("Dead Silly report v1\n".to_utf8_buffer())
		hash.update(body)
		headers.append("X-Dead-Silly-Proof: " + Crypto.new().sign(HashingContext.HASH_SHA256, hash.finish(), Args.identity).hex_encode())
	var success: bool = false
	if req.request_raw(url, headers, HTTPClient.METHOD_POST, body) == OK:
		var done: Array = await req.request_completed
		success = done[0] == HTTPRequest.RESULT_SUCCESS and (int(done[1]) == 204 if direct else int(done[1]) / 100 == 2)
	req.queue_free()
	return success

func _retire(n: Dictionary) -> void:
	_retired[n["id"]] = true
	n["sent"] = true
	_job(Store.update.bind(n))

# A host can carry a note, but cannot volunteer to collect old screenshots by claiming to be the owner.
func _packet(m: Dictionary) -> void:
	if not App.net or not App.net.relay or App.net.relay.state != Link.OPEN:
		return
	var relay := App.net.relay
	if App.net != _session:
		_reset()
		_session = App.net
	match m.get("a"):
		"offer":
			if Args.identity != null or _url != "":
				return
			_receiver = ""
			_out = {}
			_nonce.clear()
			if m.get("pid") is int and m["pid"] > 0:
				_nonce = Crypto.new().generate_random_bytes(32)
				App.send({"t": "feedback", "a": "ask", "nonce": _nonce})
		"ask":
			if _listening and m.get("pid") is int and m.get("nonce") is PackedByteArray and m["nonce"].size() == 32:
				var now: int = Time.get_ticks_msec()
				if _signed.size() >= 64 or now < _signed.get(m["pid"], 0):
					return
				_signed[m["pid"]] = now + 900
				var proof: PackedByteArray = Crypto.new().sign(HashingContext.HASH_SHA256, Auth.feedback(m["nonce"], relay.context(), relay.seat), Args.identity)
				App.send({"t": "feedback", "a": "proof", "pid": m["pid"], "seat": relay.seat, "proof": proof})
		"proof":
			if _nonce.is_empty() or not m.get("name") is String or not m.get("proof") is PackedByteArray or m["proof"].size() > 512:
				return
			if not m.get("seat") is int or not relay.seats.has(m.seat) or m.seat == relay.seat:
				return
			if Crypto.new().verify(HashingContext.HASH_SHA256, Auth.feedback(_nonce, relay.context(), m.seat), m["proof"], Auth.verifier()):
				_nonce.clear()
				_receiver_seat = m.seat
				_receiver_room = relay.context()
				_receiver = m["name"].left(32)
				retry()
		"piece":
			if _listening and m.get("pid") is int and m.get("name") is String and Relay.valid_piece(m):
				_receive(m)
		"ack":
			if _out.has("data") and m.get("id") == _out["id"] and m.get("next") is int:
				_ack(m["next"])

func _send_piece(now: int) -> void:
	if _notes.is_empty() or now < _next or _uploading or _notes[0].has("from"):
		return
	if _out.is_empty():
		var n: Dictionary = _notes[0]
		if _direct != "" and not _retry_after.has(n.id):
			return
		_out = {"id": n["id"]}
		_job(Store.picture.bind(n), _start.bind(_out))
		return
	if not _out.has("data"):
		return
	if now > _out["deadline"]:
		_out = {}
		_next = now + Relay.INTERVAL
		return
	var at: int = _out["at"]
	var data: PackedByteArray = _out["data"]
	if at >= data.size() or at - _out["ack"] >= 4 * Relay.CHUNK:
		return
	var part: PackedByteArray = data.slice(at, at + Relay.CHUNK)
	var m := {"t": "feedback", "a": "piece", "id": _out["id"], "at": at, "data": part, "size": data.size()}
	if at == 0:
		m.merge(Relay.metadata(_notes[0]))
	App.send(m)
	_out["at"] += part.size()
	_next = now + 300

func _start(data: PackedByteArray, transfer: Dictionary) -> void:
	if not is_same(_out, transfer):
		return
	if data.is_empty() or data.size() > Relay.MAX_BYTES:
		_notes.pop_front()
		_out = {}
		return
	var now: int = Time.get_ticks_msec()
	_out.merge({"data": data, "at": 0, "ack": 0, "start": now, "deadline": now + 60000})

func _ack(offset: int) -> void:
	if offset < _out["ack"] or offset > _out["at"]:
		return
	_out["ack"] = offset
	if offset == _out["data"].size():
		_retire(_notes.pop_front())
		_done += 1
		_status()
		_next = _out["start"] + Relay.INTERVAL + 500
		_out = {}
		get_parent().say(Data.text("feedback_delivered", {"name": _receiver}))

func _receive(m: Dictionary) -> void:
	var pid: int = m["pid"]
	var current: Dictionary = _incoming.get(pid, {})
	if m["at"] == 0:
		var now: int = Time.get_ticks_msec()
		if now < current.get("due", 0) or current.get("count", 0) >= Relay.LIMIT or _received >= 8 * Relay.LIMIT:
			return
		if current.is_empty() and _incoming.size() >= 16:
			return
		_received += 1
		var n: Dictionary = Relay.metadata(m)
		n.merge({"from": m["name"].left(32).strip_edges(), "id": m["id"], "sent": false})
		current = {"note": n, "size": m["size"], "data": PackedByteArray(), "due": now + Relay.INTERVAL - 500, "count": current.get("count", 0) + 1}
		_incoming[pid] = current
	if current.is_empty() or current["note"]["id"] != m["id"] or current["size"] != m["size"] or current["data"].size() != m["at"]:
		return
	current["data"].append_array(m["data"])
	var ack := {"t": "feedback", "a": "ack", "pid": pid, "id": m["id"], "next": current["data"].size()}
	if ack["next"] == current["size"]:
		_job(Store.receive.bind(current["note"], current["data"]), _received_note.bind(ack, _session))
	else:
		App.send(ack)

func _received_note(n: Dictionary, ack: Dictionary, session: NetClient) -> void:
	if n.is_empty():
		return
	if _session == session:
		App.send(ack)
	if not n.has("duplicate"):
		_enqueue(n)
