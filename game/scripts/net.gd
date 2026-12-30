class_name Net
extends Node
## Partie à plusieurs sur le même Wi-Fi, sans internet ni serveur.
## L'hôte tient le salon et conduit les robots ; chaque téléphone simule sa
## propre voiture et envoie sa position 30 fois par seconde.
##
## Découverte : le client interroge le réseau local, l'hôte répond. Pas besoin
## de recevoir de diffusion, que beaucoup de téléphones filtrent.

signal lobby_changed
signal found_changed
signal started(roster: Array, speed: float, race: int, map: String, fun: bool, guns: bool)
signal event(slot: int, what: String, data: Array)
signal closed(reason: String)
signal taken_over(slot: int)

const PORT := 24555
const ASK_PORT := 24556
const VERSION := 10
const ASK := "MINIDRIFT?"

var active := false
var hosting := false
var robots := true
var players := {}            # identifiant -> nom
var looks := {}              # identifiant -> voiture choisie (chez l'hôte)
var my_look := Models.LOOK.duplicate()
var roster: Array = []       # [{peer, name, look, robot}], dans l'ordre de la grille
var found := {}              # ip -> {name, players, open, seen}
var race := 0
var racing := false
var cars_by_slot: Array[Car] = []

var _answer: PacketPeerUDP
var _ask: PacketPeerUDP
var _clock := 0.0
var _next_ask := 0.0
var _sweep := -1
var _joining := 0.0

func _ready() -> void:
	multiplayer.peer_disconnected.connect(_left)
	multiplayer.connected_to_server.connect(func():
		_joining = 0.0
		_hello.rpc_id(1, my_name(), VERSION, my_look))
	multiplayer.connection_failed.connect(func(): _stop("Connexion impossible"))
	multiplayer.server_disconnected.connect(func(): _stop("L'hôte a quitté la partie"))

static func my_name() -> String:
	var n := OS.get_model_name()
	return "Joueur" if n == "" or n == "GenericDevice" else n.left(22)

## Adresses Wi-Fi ou Ethernet seulement : jamais le réseau mobile.
static func local_ips() -> Array[String]:
	var out: Array[String] = []
	for i in IP.get_local_interfaces():
		var nm := str(i.name).to_lower()
		var fr := str(i.friendly).to_lower()
		var ok := false
		for p in ["wl", "ap", "swlan", "eth", "en", "wi-fi", "ethernet"]:
			ok = ok or nm.begins_with(p) or fr.begins_with(p)
		if not ok:
			continue
		for a: String in i.addresses:
			var q := a.split(".")
			if q.size() == 4 and (q[0] == "10" or a.begins_with("192.168.") or (q[0] == "172" and int(q[1]) >= 16 and int(q[1]) <= 31)):
				out.append(a)
	return out

# ---------------------------------------------------------------- salon

func host() -> bool:
	leave()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, 3) != OK:
		return false
	multiplayer.multiplayer_peer = p
	active = true
	hosting = true
	players = {1: my_name()}
	looks = {1: my_look}
	_answer = PacketPeerUDP.new()
	_answer.bind(ASK_PORT)
	lobby_changed.emit()
	return true

func join(ip: String) -> bool:
	leave()
	var p := ENetMultiplayerPeer.new()
	if not ip.is_valid_ip_address() or p.create_client(ip, PORT) != OK:
		return false
	multiplayer.multiplayer_peer = p
	active = true
	_joining = 6.0
	lobby_changed.emit()
	return true

func leave() -> void:
	search(false)
	if _answer:
		_answer.close()
		_answer = null
	if active:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = false
	hosting = false
	racing = false
	players = {}
	looks = {}
	roster = []
	cars_by_slot = []
	_joining = 0.0

func _stop(reason: String) -> void:
	if active:
		leave()
		closed.emit(reason)

func _left(id: int) -> void:
	if not hosting:
		return
	players.erase(id)
	looks.erase(id)
	_push_lobby()
	# un robot reprend la voiture d'un joueur parti en pleine course
	if racing:
		for s in roster.size():
			if roster[s].peer == id:
				_takeover.rpc(s)

@rpc("any_peer", "call_remote", "reliable")
func _hello(nm: String, version: int, look: Dictionary) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if version != VERSION:
		_refuse.rpc_id(id, "Les deux téléphones doivent avoir la même version du jeu")
		return
	if racing or players.size() >= 4:
		_refuse.rpc_id(id, "Course en cours, réessaie juste après" if racing else "La partie est complète")
		return
	# deux téléphones identiques : on numérote
	var base := nm.left(22)
	var full := base
	var k := 2
	while full in players.values():
		full = "%s (%d)" % [base, k]
		k += 1
	players[id] = full
	looks[id] = Models.clean(look)
	_push_lobby()

@rpc("authority", "call_remote", "reliable")
func _refuse(reason: String) -> void:
	_stop(reason)

func _push_lobby() -> void:
	_lobby.rpc(players)
	lobby_changed.emit()

@rpc("authority", "call_remote", "reliable")
func _lobby(p: Dictionary) -> void:
	players = p
	lobby_changed.emit()

# ---------------------------------------------------------------- course

func start(speed: float, map := "cuisine", fun := true, guns := true) -> void:
	if not hosting:
		return
	var humans := []
	var free := Models.KINDS.duplicate()
	for id in players:
		humans.append({"peer": id, "name": players[id], "look": looks[id], "robot": false})
		free.erase(looks[id].kind)
	humans.shuffle()
	# les robots prennent les voitures que personne n'a choisies
	free.shuffle()
	var r := []
	while robots and r.size() + humans.size() < 4:
		var k: String = free.pop_front()
		r.append({"peer": 1, "name": Models.NAMES[k], "look": Models.robot(k), "robot": true})
	r.append_array(humans)       # les robots partent devant, comme en solo
	_start.rpc(r, speed, race + 1, map, fun, guns)

@rpc("authority", "call_local", "reliable")
func _start(r: Array, speed: float, n: int, map: String, fun: bool, guns: bool) -> void:
	# pas encore accepté dans le salon : cette course n'est pas pour nous
	var mine := false
	for e in r:
		mine = mine or (e.peer == multiplayer.get_unique_id() and not e.robot)
	if not mine:
		return
	roster = r
	race = n
	racing = true
	started.emit(r, speed, n, map if Track.MAPS.has(map) else "cuisine", fun, guns)

@rpc("authority", "call_local", "reliable")
func _takeover(slot: int) -> void:
	if slot < roster.size():
		roster[slot].peer = 1
		roster[slot].robot = true
		taken_over.emit(slot)

## Surprises : boîte prise, peau posée ou écrasée, ketchup.
func tell(slot: int, what: String, data := []) -> void:
	if active and slot >= 0:
		_event.rpc(race, slot, what, data)

@rpc("any_peer", "call_remote", "reliable")
func _event(n: int, slot: int, what: String, data: Array) -> void:
	if n != race or slot < 0 or slot >= roster.size() or roster[slot].peer != multiplayer.get_remote_sender_id():
		return
	event.emit(slot, what, data)

func send(slot: int, state: PackedFloat32Array) -> void:
	_state.rpc(race, slot, state)

@rpc("any_peer", "call_remote", "unreliable")
func _state(n: int, slot: int, st: PackedFloat32Array) -> void:
	if n != race or slot < 0 or slot >= cars_by_slot.size() or st.size() != Car.STATE_SIZE:
		return
	# chacun ne peut déplacer que ses propres voitures
	if roster[slot].peer != multiplayer.get_remote_sender_id():
		return
	for v in st:
		if not is_finite(v):
			return
	cars_by_slot[slot].receive(st)

# ---------------------------------------------------------------- découverte

func search(on: bool) -> void:
	if on and _ask == null:
		found = {}
		_ask = PacketPeerUDP.new()
		_ask.set_broadcast_enabled(true)
		_ask.bind(0)
		_next_ask = 0.0
	elif not on and _ask:
		_ask.close()
		_ask = null

func _process(dt: float) -> void:
	_clock += dt
	if _joining > 0.0:
		_joining -= dt
		if _joining <= 0.0:
			_stop("Pas de réponse de l'hôte")
	if _answer:
		while _answer.get_available_packet_count() > 0:
			var q := _answer.get_packet().get_string_from_utf8()
			if q == ASK:
				_answer.set_dest_address(_answer.get_packet_ip(), _answer.get_packet_port())
				_answer.put_packet(JSON.stringify({"jeu": "minidrift", "v": VERSION, "nom": my_name(),
					"n": players.size(), "libre": not racing and players.size() < 4}).to_utf8_buffer())
	if _ask:
		_search_step()

func _search_step() -> void:
	var ask := ASK.to_utf8_buffer()
	if _clock >= _next_ask:
		_next_ask = _clock + 3.0
		_sweep = 1
		for a in ["255.255.255.255", "127.0.0.1"]:
			_ask.set_dest_address(a, ASK_PORT)
			_ask.put_packet(ask)
	# une poignée d'adresses par image, pour ne pas inonder la box
	if _sweep > 0:
		for ip in local_ips():
			var base := ip.substr(0, ip.rfind(".") + 1)
			for k in range(_sweep, mini(_sweep + 8, 255)):
				_ask.set_dest_address(base + str(k), ASK_PORT)
				_ask.put_packet(ask)
		_sweep = _sweep + 8 if _sweep + 8 < 255 else -1
	var changed := false
	while _ask.get_available_packet_count() > 0:
		var raw := _ask.get_packet()
		var ip := _ask.get_packet_ip()
		var j = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() < 400 else null
		if j is Dictionary and j.get("jeu") == "minidrift":
			var own := local_ips()
			if ip == "127.0.0.1" and not own.is_empty():
				ip = own[0]
			found[ip] = {"name": str(j.get("nom", "?")).left(22), "players": int(j.get("n", 1)),
				"open": bool(j.get("libre", false)) and int(j.get("v", 0)) == VERSION, "seen": _clock}
			changed = true
	for ip in found.keys():
		if _clock - found[ip].seen > 8.0:
			found.erase(ip)
			changed = true
	if changed:
		found_changed.emit()
