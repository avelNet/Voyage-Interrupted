extends SceneTree
## Run with either -- solo, -- host <port> or -- client <port>.

const TIMEOUT := 36.0
const ROUTE := [Vector2(8.2,12),Vector2(8.2,6.65),Vector2(8.2,-5.7),Vector2(-5.2,-5.7),Vector2(-5.2,-14.3)]

var game: Node
var profile: String
var step := 0
var saw_flood := false
var pump_requested := false
var went_up := false
var guest_moved := false
var won := false
var restart_sent := false
var completed_at := 0.0
var elapsed := 0.0
var finishing := false

func _initialize() -> void:
	call_deferred("_load_test")

func _load_test() -> void:
	var arguments := OS.get_cmdline_user_args()
	profile = arguments[0]
	game = load("res://scenes/ship.tscn").instantiate()
	root.add_child(game)
	var port := int(arguments[1]) if arguments.size() > 1 else 27271
	if profile == "host":
		game._host(port)
	elif profile == "client":
		game._join("127.0.0.1",port)
	elif profile == "solo":
		game._solo()
		# Accelerate the loss case. The co-op case traverses the physical level in real time.
		game.elapsed = game.ALARM
	else:
		_fail("unknown profile")
	physics_frame.connect(_frame)

func _frame() -> void:
	if finishing:
		return
	elapsed += 1.0/60.0
	if elapsed > TIMEOUT:
		_fail("timeout, stage %s, route step %d, players %d, position %s" % [
			game.phase,step,game.players.size(),game.local.position if game.local else "none"])
		return
	if profile == "solo":
		_solo_frame()
		return

	if game.phase == game.Phase.LOBBY:
		if won:
			print("PASS ",profile,": crew evacuation, synchronized flood and pump, return to lobby")
			_done()
		elif profile == "host" and game.players.size() == 2:
			game._begin_round()
		return

	if game.phase == game.Phase.LOST:
		_fail("round lost at step %d: %s" % [step,game.end_reason])
		return
	if game.phase == game.Phase.ESCAPED:
		if not saw_flood or not game.pump_used or not went_up or not guest_moved or game.players.size()!=2:
			_fail("evacuation skipped a required multiplayer assertion; flood=%s pump=%s upstairs=%s remote_moved=%s" %
				[saw_flood,game.pump_used,went_up,guest_moved])
			return
		if not won:
			won = true
			completed_at = elapsed
		if profile == "host" and not restart_sent and elapsed - completed_at > 0.6:
			restart_sent = true
			game._reset_lobby()
		return

	var point: Vector3 = game.local.position
	if game.phase == game.Phase.FLOOD:
		saw_flood = true
	if point.y > 3.7:
		went_up = true
	for peer_id in game.players:
		var peer = game.players[peer_id]
		if peer != game.local and peer.position.x > 6.2:
			guest_moved = true

	if step >= ROUTE.size():
		_drive(Vector2.ZERO)
		return
	var difference: Vector2 = ROUTE[step] - Vector2(point.x,point.z)
	if difference.length() < 0.31:
		_drive(Vector2.ZERO)
		if step == 1:
			if game.phase != game.Phase.FLOOD:
				return
			if profile == "client" and not pump_requested:
				pump_requested = true
				var event := InputEventAction.new()
				event.action = "use"
				event.pressed = true
				Input.parse_input_event(event)
			if not game.pump_used:
				return
		step += 1
	else:
		_drive(difference.limit_length(1.0))

func _solo_frame() -> void:
	if game.phase == game.Phase.FLOOD and not saw_flood:
		saw_flood = true
		game.flood_clock = game.FLOOD_DURATION * 0.9
	elif game.phase == game.Phase.LOST and not restart_sent:
		restart_sent = true
		var event := InputEventAction.new()
		event.action = "restart"
		event.pressed = true
		Input.parse_input_event(event)
	elif restart_sent and game.phase == game.Phase.LOBBY:
		print("PASS solo: rising water causes defeat, R returns to room")
		_done()

func _drive(vector: Vector2) -> void:
	var actions := {"left":-vector.x,"right":vector.x,"forward":-vector.y,"back":vector.y}
	for name in actions:
		if actions[name] > 0.013:
			Input.action_press(name,actions[name])
		else:
			Input.action_release(name)

func _fail(message: String) -> void:
	printerr("FAIL ",profile,": ",message)
	quit(1)

func _done() -> void:
	finishing = true
	await create_timer(0.35).timeout
	game._leave()
	game.queue_free()
	await create_timer(0.25).timeout
	quit()
