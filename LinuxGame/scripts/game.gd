extends Node3D

const Ship = preload("res://scripts/ship.gd")
const Passenger = preload("res://scripts/passenger.gd")
const HUD = preload("res://scripts/hud.gd")
const ALARM := 7.0
const FLOOD_DURATION := 54.0
const PUMP_PAUSE := 12.0
const MAX_PLAYERS := 4
const SYNC_INTERVAL := 0.07

enum Mode { MENU, SOLO, HOST, JOINING, CLIENT }
enum Phase { LOBBY, WARNING, FLOOD, ESCAPED, LOST }

var mode: Mode = Mode.MENU
var phase: Phase = Phase.LOBBY
var ship: Ship
var hud: HUD
var menu_camera: Camera3D
var players := {}
var slots := {}
var epoch := 0
var local: Passenger
var elapsed := 0.0
var flood_clock := 0.0
var pump_pause := 0.0
var water_height := -0.2
var pump_used := false
var sync_left := 0.0
var join_timeout := 0.0
var port := 27190
var mouse_paused := false
var alarm: AudioStreamPlayer
var end_reason := ""

func _ready() -> void:
	_key("left",KEY_A,KEY_LEFT)
	_key("right",KEY_D,KEY_RIGHT)
	_key("forward",KEY_W,KEY_UP)
	_key("back",KEY_S,KEY_DOWN)
	_key("run",KEY_SHIFT)
	_key("use",KEY_E)
	_key("start_round",KEY_ENTER,KEY_KP_ENTER)
	_key("restart",KEY_R)

	ship = Ship.new()
	add_child(ship)
	menu_camera = Camera3D.new()
	menu_camera.position = Vector3(-6,6,10)
	menu_camera.rotation_degrees = Vector3(-11,-22,0)
	add_child(menu_camera)
	menu_camera.current = true

	hud = HUD.new()
	add_child(hud)
	hud.solo_requested.connect(_solo)
	hud.host_requested.connect(_host)
	hud.join_requested.connect(_join)
	hud.leave_requested.connect(_leave)
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)

	alarm = AudioStreamPlayer.new()
	alarm.stream = preload("res://art/alarm.wav")
	alarm.volume_db = -13.0
	add_child(alarm)

func _process(delta: float) -> void:
	if mode == Mode.MENU:
		return
	if mode == Mode.JOINING:
		join_timeout -= delta
		if join_timeout <= 0:
			_leave("Хост не ответил. Проверьте адрес, UDP-порт и брандмауэр.")
		return

	for peer_id in players:
		if players[peer_id] != local:
			players[peer_id].animate_remote(delta)

	if phase == Phase.FLOOD and not _is_host():
		pump_pause = maxf(0, pump_pause - delta)
		if pump_pause == 0:
			flood_clock = minf(FLOOD_DURATION, flood_clock + delta)
	elif phase == Phase.WARNING and not _is_host():
		elapsed = minf(ALARM, elapsed + delta)

	_update_presentation()

func _physics_process(delta: float) -> void:
	if local == null:
		return

	if phase == Phase.LOBBY or phase == Phase.WARNING or phase == Phase.FLOOD:
		var movement := Vector2.ZERO
		if not mouse_paused:
			movement = Input.get_vector("left","right","forward","back")
		local.move_local(movement,Input.is_action_pressed("run"),delta)

	if _is_host():
		_tick_round(delta)

	sync_left -= delta
	if sync_left > 0:
		return
	sync_left = SYNC_INTERVAL
	if mode == Mode.CLIENT:
		_submit_pose.rpc_id(1,epoch,local.position,local.rotation.y,local.pace())
	elif mode == Mode.HOST and players.size() > 1:
		var poses := {}
		for peer_id in players:
			var player: Passenger = players[peer_id]
			poses[peer_id] = [player.position,player.rotation.y,player.pace()] if player == local else [
				player.remote_position,player.remote_yaw,player.remote_pace]
		_receive_snapshot.rpc(epoch,poses,elapsed,flood_clock,pump_pause)

func _unhandled_input(event: InputEvent) -> void:
	if local == null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not mouse_paused:
		local.look(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and mouse_paused:
		if phase == Phase.LOBBY or phase == Phase.WARNING or phase == Phase.FLOOD:
			_capture()
	elif event.is_action_pressed("ui_cancel"):
		_release()
	elif event.is_action_pressed("start_round") and phase == Phase.LOBBY and _is_host():
		_begin_round()
	elif event.is_action_pressed("restart") and (phase == Phase.ESCAPED or phase == Phase.LOST) and _is_host():
		_reset_lobby()
	elif event.is_action_pressed("use") and phase == Phase.FLOOD:
		if mode == Mode.CLIENT:
			_request_pump.rpc_id(1,epoch)
		else:
			_use_pump(_my_id())

func _key(action: StringName, physical_key: Key, second: Key = KEY_NONE) -> void:
	InputMap.add_action(action)
	for code in [physical_key, second]:
		if code != KEY_NONE:
			var key := InputEventKey.new()
			key.physical_keycode = code
			InputMap.action_add_event(action,key)

func _my_id() -> int:
	return 1 if mode == Mode.SOLO else multiplayer.get_unique_id()

func _is_host() -> bool:
	return mode == Mode.SOLO or mode == Mode.HOST

func _solo() -> void:
	if mode == Mode.JOINING:
		_leave()
	mode = Mode.SOLO
	slots = {1:0}
	_reset_lobby()
	_begin_round()

func _host(listen_port: int) -> void:
	if mode == Mode.JOINING:
		_leave()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(listen_port, MAX_PLAYERS-1)
	if error != OK:
		hud.set_notice("Не удалось открыть UDP-порт %d. Попробуйте другой порт." % listen_port)
		return
	port = listen_port
	mode = Mode.HOST
	slots = {1:0}
	multiplayer.multiplayer_peer = peer
	_reset_lobby()

func _join(address: String, target_port: int) -> void:
	if mode != Mode.MENU:
		return
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address,target_port)
	if error != OK:
		_leave("Не удалось подключиться к этому адресу.")
		return
	mode = Mode.JOINING
	join_timeout = 12.0
	multiplayer.multiplayer_peer = peer
	hud.set_notice("Подключение к %s:%d…" % [address,target_port])

func _connected() -> void:
	join_timeout = 12.0
	hud.set_notice("Подключено. Ожидаем комнату…")

func _connection_failed() -> void:
	_leave("Не удалось подключиться. Проверьте адрес и UDP-порт.")

func _server_disconnected() -> void:
	_leave("Связь с хостом потеряна или рейс уже начался.")

func _peer_connected(peer_id: int) -> void:
	if mode != Mode.HOST:
		return
	if phase != Phase.LOBBY:
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return
	for slot in range(MAX_PLAYERS):
		if not slots.values().has(slot):
			slots[peer_id] = slot
			break
	_apply_roster()
	_state_changed.rpc(epoch,slots,phase,elapsed,flood_clock,pump_pause,pump_used,end_reason)

func _peer_disconnected(peer_id: int) -> void:
	if mode != Mode.HOST:
		return
	slots.erase(peer_id)
	_apply_roster()
	if players.size() > 1:
		_state_changed.rpc(epoch,slots,phase,elapsed,flood_clock,pump_pause,pump_used,end_reason)

func _apply_roster() -> void:
	for peer_id in players.keys():
		if not slots.has(peer_id):
			players[peer_id].queue_free()
			players.erase(peer_id)
	for peer_id in slots:
		if players.has(peer_id):
			continue
		var passenger := Passenger.new()
		passenger.name = "Passenger_%d" % peer_id
		add_child(passenger)
		passenger.prepare(peer_id, peer_id == _my_id(), slots[peer_id])
		passenger.reset_at(Ship.SPAWNS[slots[peer_id]])
		players[peer_id] = passenger
		if peer_id == _my_id():
			local = passenger
	hud.show_game()

func _leave(message: String = "") -> void:
	mode = Mode.MENU
	var peer := multiplayer.multiplayer_peer
	if peer != null:
		peer.close()
		multiplayer.multiplayer_peer = null
	for player in players.values():
		player.queue_free()
	players.clear()
	slots.clear()
	local = null
	_release()
	menu_camera.current = true
	hud.show_menu(message)
	alarm.stop()
	ship.set_flood(false,-0.2,false,false)

func _reset_lobby() -> void:
	epoch += 1
	elapsed = 0.0
	flood_clock = 0.0
	pump_pause = 0.0
	pump_used = false
	end_reason = ""
	water_height = -0.2
	phase = Phase.LOBBY
	_apply_roster()
	_reset_passengers()
	_release()
	_send_state()

func _begin_round() -> void:
	epoch += 1
	phase = Phase.WARNING
	elapsed = 0.0
	flood_clock = 0.0
	pump_pause = 0.0
	pump_used = false
	_reset_passengers()
	_capture()
	_send_state()

func _reset_passengers() -> void:
	for peer_id in players:
		players[peer_id].reset_at(Ship.SPAWNS[slots[peer_id]])
	alarm.stop()

func _tick_round(delta: float) -> void:
	if phase == Phase.WARNING:
		elapsed += delta
		if elapsed >= ALARM:
			phase = Phase.FLOOD
			alarm.play()
			_send_state()
	elif phase == Phase.FLOOD:
		if pump_pause > 0:
			pump_pause = maxf(0.0,pump_pause-delta)
		else:
			flood_clock += delta
		water_height = _height()
		var aboard := 0
		for peer_id in players:
			var point := _crew_position(peer_id)
			if _at_muster(point):
				aboard += 1
			if point.y < water_height - 1.13 or point.y < -2.9:
				_finish(Phase.LOST,"Кто-то из экипажа оказался отрезан водой.")
				return
		if aboard == players.size():
			_finish(Phase.ESCAPED,"Весь экипаж добрался до шлюпки.")
		elif flood_clock >= FLOOD_DURATION:
			_finish(Phase.LOST,"Шлюпка ушла до того, как экипаж собрался.")

func _at_muster(point: Vector3) -> bool:
	return absf(point.y - Ship.UPPER) < 0.48 and absf(point.x - Ship.MUSTER.x) < 2.55 and absf(point.z - Ship.MUSTER.z) < 1.72

func _crew_position(peer_id: int) -> Vector3:
	var player: Passenger = players[peer_id]
	return player.position if player == local else player.remote_position

func _height() -> float:
	return lerpf(-0.20,3.54,clampf(flood_clock/FLOOD_DURATION,0.0,1.0))

func _finish(result: Phase, reason: String) -> void:
	phase = result
	end_reason = reason
	_release()
	_send_state()

func _use_pump(peer_id: int) -> void:
	if phase != Phase.FLOOD or pump_used or not players.has(peer_id):
		return
	if _crew_position(peer_id).distance_to(Ship.PUMP) > 2.25:
		return
	pump_used = true
	pump_pause = PUMP_PAUSE
	if players[peer_id] != local:
		players[peer_id].gesture = 1.0
	if mode == Mode.HOST and players.size() > 1:
		_play_gesture.rpc(peer_id)
	_send_state()

func _update_presentation() -> void:
	if local == null:
		return
	var flood_visible := phase == Phase.FLOOD or phase == Phase.ESCAPED or phase == Phase.LOST
	water_height = _height()
	ship.set_flood(flood_visible,water_height,flood_visible,pump_used)
	hud.set_water_warning((water_height+0.4-local.position.y)*0.17 if flood_visible else 0)
	var hint := ""
	var title := ""
	var summary := ""
	var timer := ""
	if phase == Phase.LOBBY:
		title = "КОМНАТА  /  ЭКИПАЖ %d ИЗ %d" % [players.size(), MAX_PLAYERS]
		summary = "Хост может начать рейс. Передайте друзьям свой IP и UDP-порт %d." % port if _is_host() else "Ожидаем старта от хоста."
		hud.set_modal("Экипаж на борту",summary,"Enter — начать рейс" if _is_host() else "Рейс начнётся одновременно у всех игроков.")
	elif phase == Phase.ESCAPED or phase == Phase.LOST:
		title = "РЕЙС ЗАВЕРШЁН"
		hud.set_modal("Эвакуация завершена" if phase == Phase.ESCAPED else "Эвакуация сорвалась",
			end_reason,"R — вернуться в комнату" if _is_host() else "Хост может начать новый рейс.")
	else:
		if mouse_paused:
			hud.set_modal("Управление мышью", "Рейс продолжается.", "Кликните по игре, чтобы вернуться к управлению.")
		else:
			hud.set_modal("","","")
		if phase == Phase.WARNING:
			title = "ПАЛУБА 01  /  АВАРИЙНЫЙ СИГНАЛ"
			summary = "Поднимайтесь на верхнюю палубу. Шлюпка у точки сбора."
			timer = "Тревога через %d с" % ceili(ALARM-elapsed)
			hint = "WASD — движение    Shift — бег    Esc — курсор"
		else:
			var aboard := 0
			for peer_id in players:
				if _at_muster(_crew_position(peer_id)):
					aboard += 1
			title = "ЗАТОПЛЕНИЕ  /  У ШЛЮПКИ %d ИЗ %d" % [aboard,players.size()]
			summary = "Центральный проход закрыт. Боковая рампа справа. Соберитесь у шлюпки."
			timer = "До ухода шлюпки %d с" % ceili(maxf(0.0,FLOOD_DURATION-flood_clock)+pump_pause)
			if pump_pause > 0.0:
				timer += "  ·  насос работает"
			if not pump_used and local.position.distance_to(Ship.PUMP) < 2.25:
				hint = "E — запустить насос и выиграть 12 секунд"
	hud.set_hud(title,summary,timer,hint,phase==Phase.FLOOD)

func _capture() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	mouse_paused = false

func _release() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mouse_paused = true

func _send_state() -> void:
	if mode == Mode.HOST and players.size() > 1:
		_state_changed.rpc(epoch,slots,phase,elapsed,flood_clock,pump_pause,pump_used,end_reason)

@rpc("authority","call_remote","reliable",0)
func _state_changed(round_id: int, roster: Dictionary, state: Phase, time: float, flood: float, pause: float, used: bool, reason: String) -> void:
	if mode != Mode.CLIENT and mode != Mode.JOINING:
		return
	mode = Mode.CLIENT
	var is_new := epoch != round_id
	var previous := phase
	epoch = round_id
	slots = roster
	phase = state
	elapsed = time
	flood_clock = flood
	pump_pause = pause
	pump_used = used
	end_reason = reason
	_apply_roster()
	if is_new:
		_reset_passengers()
	if phase == Phase.WARNING and (is_new or previous != phase):
		_capture()
	elif phase == Phase.FLOOD and previous != phase:
		alarm.play()
	elif phase == Phase.LOBBY or phase == Phase.ESCAPED or phase == Phase.LOST:
		_release()

@rpc("any_peer","call_remote","unreliable_ordered",1)
func _submit_pose(round_id: int, point: Vector3, angle: float, pace: float) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if mode != Mode.HOST or round_id != epoch or not players.has(peer_id):
		return
	if not point.is_finite() or not is_finite(angle) or not is_finite(pace):
		return
	var peer: Passenger = players[peer_id]
	peer.remote_position = point.clamp(Vector3(-12,-4,-19),Vector3(12,7.6,15))
	peer.remote_yaw = wrapf(angle,-PI,PI)
	peer.remote_pace = clampf(pace,0.0,1.0)

@rpc("authority","call_remote","unreliable_ordered",1)
func _receive_snapshot(round_id: int, poses: Dictionary, time: float, flood: float, pause: float) -> void:
	if mode != Mode.CLIENT or round_id != epoch:
		return
	# Reliable phase changes may overtake an older pose packet on channel 1.
	if phase == Phase.WARNING:
		elapsed = maxf(elapsed,time)
	elif phase == Phase.FLOOD and flood >= flood_clock-SYNC_INTERVAL*2.0:
		flood_clock = maxf(flood_clock,flood)
		pump_pause = pause if pump_used else 0.0
	for peer_id in poses:
		if not players.has(peer_id) or players[peer_id] == local:
			continue
		var peer: Passenger = players[peer_id]
		peer.remote_position = poses[peer_id][0]
		peer.remote_yaw = poses[peer_id][1]
		peer.remote_pace = poses[peer_id][2]

@rpc("any_peer","call_remote","reliable",0)
func _request_pump(round_id: int) -> void:
	if mode == Mode.HOST and epoch == round_id:
		_use_pump(multiplayer.get_remote_sender_id())

@rpc("authority","call_remote","reliable",0)
func _play_gesture(peer_id: int) -> void:
	if players.has(peer_id) and players[peer_id] != local:
		players[peer_id].gesture = 1.0
