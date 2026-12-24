class_name FutsalOnline
extends Node

var room: String = ""
var status: String = "Hämtar spelticket…"
var latest: Dictionary = {}
var socket := WebSocketPeer.new()
var ticket_request: HTTPRequest
var connected: bool = false
var send_time: float = 0.0
var pending: Dictionary = {}
var opened: bool = false
var connecting_time: float = 0.0

func start_room(code: String, origin: String) -> void:
	room = code
	if not origin.begins_with("http"):
		status = "Multiplayer kräver webbversionen."
		return
	ticket_request = HTTPRequest.new()
	ticket_request.timeout = 30
	add_child(ticket_request)
	ticket_request.request_completed.connect(_on_ticket)
	var error := ticket_request.request(origin+"/api/game-ticket",PackedStringArray(["Content-Type: application/json"]),HTTPClient.METHOD_POST,JSON.stringify({"roomId":room,"game":"fight-club"}))
	if error != OK: status = "Kunde inte hämta spelticket."

func _on_ticket(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		var error_data: Variant = JSON.parse_string(body.get_string_from_utf8()) if not body.is_empty() else null
		status = str(error_data.get("error","Anslutningen misslyckades.")) if error_data is Dictionary else "Anslutningen misslyckades (%d / %d)." % [result,code]
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary or not data.get("ticket") is String or not data.get("socketUrl") is String:
		status = "Ogiltigt svar från servern."
		return
	socket.supported_protocols = PackedStringArray(["inkastarna.fight.v1","fight-ticket."+str(data["ticket"])])
	if socket.connect_to_url(str(data["socketUrl"])) != OK:
		status = "Kunde inte öppna spelanslutningen."
		return
	status = "Ansluter till rum "+room+"…"
	opened = true

func _process(delta: float) -> void:
	if not opened: return
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_CONNECTING:
		connecting_time += delta
		if connecting_time > 15:
			socket.close()
			opened = false
			status = "Anslutningen tog för lång tid."
		return
	if state == WebSocketPeer.STATE_CLOSED:
		connected = false
		opened = false
		status = "Anslutningen stängdes. Tryck R för att försöka igen."
		return
	if state != WebSocketPeer.STATE_OPEN: return
	while socket.get_available_packet_count()>0:
		var data: Variant = JSON.parse_string(socket.get_packet().get_string_from_utf8())
		if data is Dictionary and data.get("type") == "state" and data.get("players",[]).size()==10:
			latest = data
			connected = true
			status = "ONLINE · "+room

func submit(input: Dictionary, delta: float) -> void:
	if not connected: return
	for key: String in ["light","heavy","fightHeavy","headbutt","touchLeg","dodge","jump","slide","grab","shoot","pass","special","switch"]:
		pending[key] = bool(pending.get(key,false)) or bool(input.get(key,false))
	for key: String in ["x","z","guard","sprint","grabHeld"]: pending[key] = input.get(key,0)
	if bool(input.get("pass",false)): pending["passSlot"] = input.get("passSlot",-1)
	pending["targetSlot"] = input.get("targetSlot",-1)
	send_time += delta
	if send_time < .05: return
	send_time = 0
	pending["type"] = "input"
	socket.send_text(JSON.stringify(pending))
	pending.clear()

func _exit_tree() -> void:
	if opened: socket.close()
