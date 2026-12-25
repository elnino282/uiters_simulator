extends SceneTreeTest
## godot --headless --path game --script res://tests/pingpong_netcode_test.gd
const EASY: PingpongAIParams = preload("res://data/minigames/pingpong/ai_easy.tres")


func run_tests() -> void:
	_timers()
	_held_rally()
	_absences()
	_bursts()
	_nobody_moves()
	for rtt: int in [30, 80, 150, 250]:
		_link(rtt)
	_link(80, 4)
	_link(150, 3)
	check(true, "Ran to the end")


func _timers() -> void:
	var play := PingpongServerMatch.new(1, 0)
	for i in PingpongServerMatch.COUNTDOWN:
		play.step()
	check_eq(play.game.tick, 0, "Three seconds before play")
	play.input(0, 1, 0, PingpongInput.pack(0.2, 1.45, true))
	play.input(0, 1, 0, 20)
	play.input(0, 2, 9999, 1)
	play.input(0, 2, 0, -1)
	check_eq(play.queues[0].size(), 1, "Duplicate, future and invalid pointer inputs are ignored")
	for i in PingpongServerMatch.SERVE:
		play.step()
	check_eq(play.game.score, [0, 1], "One point for a late serve")
	check_eq(play.point_reason, PingpongMatch.TIMEOUT, "A timeout has its own reason")
	for i in PingpongServerMatch.PARAMS.point_pause_ticks:
		play.step()
	play.drop(0)
	var held := play.game.snapshot()
	for i in PingpongServerMatch.HOLD - 1:
		play.step()
	check_eq(play.game.snapshot(), held, "Everything freezes while disconnected")
	play.resume(0)
	for i in PingpongServerMatch.COUNTDOWN:
		play.step()
	check_eq(play.game.snapshot(), held, "Three seconds to prepare after reconnect")
	for i in PingpongServerMatch.SERVE + PingpongServerMatch.PARAMS.point_pause_ticks:
		play.step()
	check_eq(play.game.winner, 1, "Two missed serves forfeit")
	play = PingpongServerMatch.new(2, 1)
	play.drop(1)
	for i in PingpongServerMatch.HOLD:
		play.step()
	check_eq(play.game.winner, 0, "A 30 s absence forfeits")
	play = PingpongServerMatch.new(3, 1)
	play.drop(0)
	play.drop(1)
	for i in PingpongServerMatch.HOLD:
		play.step()
	check(play.cancelled and play.game.winner == -1, "Two absences cancel the match")


## A seat with a ball to meet keeps the inputs a burst brings, in order; one without gives up all but a cushion.
func _bursts() -> void:
	var play := PingpongServerMatch.new(2, 0)
	play.countdown = 0
	play.input(1, 1, 0, PingpongInput.pack(-0.5, 1.5))
	play.step()
	for seq in range(2, 9):
		play.input(1, seq, 1, PingpongInput.pack(0.6, 1.5, seq == 2))
	play.step()
	check_eq(play.queues[1].size(), PingpongServerMatch.CUSHION, "The receiver of a serve keeps only a cushion of a burst")
	check_eq(play.game.paddles[1].velocity, Vector3.ZERO, "No false swing when the fresh sample was dropped")
	play.step()
	play.step()
	check_eq(play.ack[1], 8, "Caught up with the burst")
	for seq in range(1, 6):
		play.input(0, seq, 3, PingpongInput.pack(0.0, 1.9 - 0.05 * seq))
	for seq in range(1, 6):
		play.step()
		check_eq(play.ack[0], seq, "The server's swing is played sample by sample")
	for seq in range(6, 11):
		play.input(0, seq, 8, PingpongInput.pack(0.1, 1.65))
	play.step()
	play.step()
	check_eq(play.ack[0], 8, "A paddle at rest does not hold up what waits behind it")
	for seq in range(11, 30):
		play.input(0, seq, 9, PingpongInput.pack(0.001 * seq, 1.6))
	check_eq(play.queues[0].size(), PingpongServerMatch.QUEUE_LIMIT, "Nothing waits longer than the limit")
	check_eq(int(play.queues[0].back().x), 29, "And the newest is kept")
	# Half a second of a slow hand (1.2 m/s) that comes all at once is no hard swing.
	play = PingpongServerMatch.new(3, 0)
	play.countdown = 0
	var fastest := 0.0
	for tick in 90:
		if tick < 30 or tick == 60:
			for seq in range(tick if tick < 30 else 30, tick + 1):
				play.input(0, seq + 1, seq, PingpongInput.pack(0.7 - 0.02 * maxi(seq - 20, 0), 1.6))
		play.step()
		fastest = maxf(fastest, play.game.paddles[0].velocity.length())
	check(fastest > 1.0 and fastest < 1.6, "No hard swing out of a gap (%.1f m/s)" % fastest)
	# Nor is the first place that counts after a client has caught up from further back.
	play.input(0, 100, play.game.tick - 70, PingpongInput.pack(0.0, 2.2, true))
	play.input(0, 101, play.game.tick, PingpongInput.pack(0.0, 0.4))
	play.step()
	check(play.ack[0] == 101 and play.game.paddles[0].velocity == Vector3.ZERO, "Nor out of a stall longer than a second")
	var client := PingpongMatchClient.new(1, play.snapshot(1))
	var sent: Array[int] = []
	client.send_input = func(_id: int, _seq: int, _tick: int, input: int) -> void: sent.append(input)
	for i in 14:
		client.advance(play.last[1])
	check(client.slow_connection() and not client.stalled, "Warn before freezing on a stall")
	play.step()
	client.snapshot(play.snapshot(1))
	check(not client.slow_connection(), "A fresh snapshot clears a gap warning")
	for i in 40:
		client.advance(play.last[1])
	check(client.stalled and not PingpongInput.is_fresh(sent.back()), "It freezes when nothing comes for half a second")
	play.step()
	client.snapshot(play.snapshot(1))
	client.advance(PingpongInput.pack(0.3, 0.9))
	check(PingpongInput.is_fresh(sent.back()), "Where the pointer went meanwhile is not a swing")


## A match with a serve of seat 0 in the air.
func _serving() -> PingpongServerMatch:
	var play := PingpongServerMatch.new(5, 0)
	play.countdown = 0
	for tick in 60:
		play.input(0, tick + 1, tick, PingpongInput.pack(0.0, 1.8 - 0.05 * tick, tick == 0))
		play.step()
		if play.game.phase == PingpongMatch.Phase.RALLY:
			break
	check_eq(play.game.phase, PingpongMatch.Phase.RALLY, "The serve is on its way")
	return play


## A dropped connection does not stop a ball in play: the point is played out, then the match waits.
func _held_rally() -> void:
	var play := _serving()
	var ball := play.game.sim.position
	play.drop(1)
	play.step()
	check(play.game.sim.position != ball and not play.holding(), "The ball flies on when the receiver drops")
	var client := PingpongMatchClient.new(0, play.snapshot(0))
	check(not client.frozen(), "And the seat that stayed plays on")
	play.resume(1)
	check(not play.holding() and play.game.phase == PingpongMatch.Phase.RALLY, "Coming back at once does not stop it either")
	play.drop(1)
	client.seq = play.ack[0]
	client.send_input = func(_id: int, seq: int, tick: int, input: int) -> void: play.input(0, seq, tick, input)
	var line: Array[Dictionary] = []
	var stops := 0
	var worst := 0.0
	for tick in 400:
		play.step()
		if play.holding():
			break
		line.append(play.snapshot(0))
		if line.size() > 6:
			client.snapshot(line.pop_front())
		var shown := client.ball_at(1.0)
		client.advance(play.last[0])
		var step := shown.distance_to(client.ball_at(1.0))
		stops += int(step < 0.001)
		worst = maxf(worst, step - client.game.sim.velocity.length() * PingpongSim.DT)
	check_eq(play.game.score, [1, 0], "The ball the absent seat left is a point")
	check(stops == 0 and worst < 0.1, "Seen to its end by who stayed (%d stops, %.2f m)" % [stops, worst])
	client.snapshot(play.snapshot(0))
	check(client.frozen() and play.game.phase == PingpongMatch.Phase.SERVE, "Then both wait before the next serve")
	var held := play.game.snapshot()
	for tick in 100:
		play.step()
	check_eq(play.game.snapshot(), held, "And nothing moves")
	play.resume(1)
	for tick in PingpongServerMatch.COUNTDOWN:
		play.step()
	check_eq(play.game.snapshot(), held, "Until the countdown of the return is over")
	play.step()
	check_eq(play.remaining, PingpongServerMatch.SERVE - 1, "Then the serve's clock runs")
	# The last point is not held: who won it does not lose the match for being away, or for leaving at once.
	for leaves: bool in [false, true]:
		play = _serving()
		play.game.score = [10, 0]
		play.last[1] = PingpongInput.pack(1.2, 2.2)
		if not leaves:
			play.drop(0)
			play.drop(1)
		for tick in 600:
			play.step()
			if play.game.is_decided() and not play.game.is_over():
				if leaves:
					play.forfeit(0, "left")
				else:
					play.away[0] = mini(play.away[0], 5)
		check(play.game.winner == 0 and play.ending.is_empty() and not play.cancelled, "Who won the last point won the match")


## Both players stop after a serve, with their paddles where a match starts.
func _nobody_moves() -> void:
	var play := PingpongServerMatch.new(1, 0)
	for tick in PingpongServerMatch.COUNTDOWN + 1:
		play.step()
	play.game.feed(Vector3(0.0, 0.0, -3.0))
	check_eq(play.game.phase, PingpongMatch.Phase.RALLY, "The ball is served")
	for tick in 60 * 600:
		play.step()
	known_bug("TB-17", play.game.is_over(), "A match in which nobody moves ends within ten minutes (score %s after %d strokes)"
			% [play.game.score, play.game.rules.strokes])


## Absences add up: a seat that keeps dropping out runs out of patience.
func _absences() -> void:
	var play := PingpongServerMatch.new(6, 0)
	play.countdown = 0
	var drops := 0
	while not play.game.is_over() and drops < 10:
		play.drop(1)
		drops += 1
		for tick in 900:
			play.step()
		if not play.game.is_over():
			play.resume(1)
	check_eq(play.game.winner, 0, "A seat away again and again gives the match up")
	check_eq(drops, 4, "After a minute of it in all")
	# Coming back at once each time holds the match up as well, by its countdown.
	play = PingpongServerMatch.new(7, 0)
	play.countdown = 0
	drops = 0
	while not play.game.is_over() and drops < 60:
		play.drop(1)
		drops += 1
		play.step()
		if not play.game.is_over():
			play.resume(1)
	check(play.game.winner == 0 and drops <= 21, "No stalling by reconnecting (%d times)" % drops)
	# However it splits them, a seat holds the match up for no longer than HOLD_TOTAL.
	for absence: int in [100, 1700, 1799]:
		play = PingpongServerMatch.new(8, 0)
		play.countdown = 0
		var held := 0
		for tick in 20000:
			if play.away[1] == 0 and play.countdown == 0:
				play.drop(1)
			elif play.away[1] > 0 and PingpongServerMatch.HOLD - play.away[1] >= absence or play.away[1] == 1:
				play.resume(1)
			if play.game.is_over():
				break
			held += int(play.holding())
			play.step()
		check(play.game.winner == 0 and held <= PingpongServerMatch.HOLD_TOTAL, "Absences of %d ticks hold it for %d" % [absence, held])
	# A serve told ahead and then held up by the other seat's absence is told when it comes.
	play = PingpongServerMatch.new(9, 0)
	play.countdown = 0
	var client := PingpongMatchClient.new(0, play.snapshot(0))
	var told := [0]
	client.send_input = func(_id: int, _seq: int, _tick: int, _input: int) -> void: pass
	client.met.connect(func(hits: PackedFloat32Array) -> void: told[0] += int(int(hits[0]) == PingpongSim.Event.PADDLE))
	for tick in 40:
		client.advance(PingpongInput.pack(0.0, 1.8 - 0.05 * tick, tick == 0))
	check_eq(told[0], 1, "A serve is told as it is played")
	play.drop(1)
	play.step()
	client.snapshot(play.snapshot(0))
	play.resume(1)
	for tick in PingpongServerMatch.COUNTDOWN + 1:
		play.step()
		client.snapshot(play.snapshot(0))
	for tick in 40:
		client.advance(PingpongInput.pack(0.0, 1.8 - 0.05 * tick, tick == 0))
	check_eq(told[0], 2, "And again when the first did not count")


## A whole match of two computers over a link of `rtt` ms, `jitter`: ticks a third of the packets come late.
func _link(rtt: int, jitter: int = 0) -> void:
	var play := PingpongServerMatch.new(1, 0)
	play.countdown = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + rtt
	var clients: Array[PingpongMatchClient] = []
	var bots: Array[PingpongAI] = []
	var up: Array[Array] = [[], []]
	var down: Array[Array] = [[], []]
	var delay := roundi(rtt * 0.03)
	var late := func(line: Array, at: int, extra: int) -> int:
		# Packets come in order, as on a WebSocket.
		var more := rng.randi_range(0, jitter) if jitter > 0 and rng.randf() < 0.33 else extra
		return maxi(at + delay + more, int(line.back()[0]) if not line.is_empty() else 0)
	var strokes := [0, 0]
	var bounces := [0, 0]
	var points := [0, 0]
	var played := 0
	var bounced := 0
	var early := 0
	var packets := 0
	# The ball on show: its longest step in a tick of a rally beside its own flight, and how often it was put back.
	var worst := [0.0, 0.0]
	var on_time := [0.0, 0.0]
	for seat in 2:
		var client := PingpongMatchClient.new(seat, play.snapshot(seat))
		clients.append(client)
		bots.append(PingpongAI.new(seat, PingpongServerMatch.PARAMS, EASY, 130 + seat))
		client.send_input = func(_id: int, seq: int, tick: int, input: int) -> void:
			up[seat].append([late.call(up[seat], play.frame, int(seq % 17 == 0) * 2), seq, tick, input])
		client.met.connect(func(hits: PackedFloat32Array) -> void:
			for at in range(0, hits.size(), PingpongSim.HIT_SIZE):
				strokes[seat] += int(int(hits[at]) == PingpongSim.Event.PADDLE)
				bounces[seat] += int(int(hits[at]) == PingpongSim.Event.TABLE))
		client.point.connect(func(_who: int, _why: StringName) -> void: points[seat] += 1)
	for i in 18000:
		if play.game.is_over():
			break
		for seat in 2:
			var client := clients[seat]
			var shown := client.ball_at(1.0)
			var was := client.game.phase
			var struck := client.game.sim.hitter
			while not down[seat].is_empty() and down[seat][0][0] <= i:
				var state: Dictionary = down[seat].pop_front()[1]
				client.snapshot(state)
				client.snapshot(state)
			client.advance(bots[seat].input(client.game))
			if was == PingpongMatch.Phase.RALLY and client.game.phase == was:
				var flight := client.game.sim.velocity.length() * PingpongSim.DT
				worst[seat] = maxf(worst[seat], shown.distance_to(client.ball_at(1.0)) - flight)
				# Not a hitter given back by the server: a stroke of the other seat that was only guessed.
				if client.game.sim.hitter == seat and struck != seat and not client.game.sim.hits.is_empty():
					on_time[seat] = maxf(on_time[seat], client.ball_at(1.0).distance_to(client.game.sim.position))
			while not up[seat].is_empty() and up[seat][0][0] <= i:
				var move: Array = up[seat].pop_front()
				play.input(seat, move[1], move[2], move[3])
		play.step()
		for at in range(0, play.hits.size(), PingpongSim.HIT_SIZE):
			played += int(int(play.hits[at]) == PingpongSim.Event.PADDLE)
			bounced += int(int(play.hits[at]) == PingpongSim.Event.TABLE)
		if play.snapshot_due:
			packets += 1
			early += int(not play.hits.is_empty() and play.frame % 3 != 0)
			for seat in 2:
				down[seat].append([late.call(down[seat], i, 4 if i % 33 == 2 else 0), play.snapshot(seat)])
	var label := "at %d ms RTT%s" % [rtt, " with jitter" if jitter > 0 else ""]
	check(play.game.is_over() and play.ending.is_empty(), "A complete match " + label)
	for seat in 2:
		for packet: Array in down[seat]:
			clients[seat].snapshot(packet[1])
		check_eq(clients[seat].game.score, play.game.score, "Final score converged " + label)
		check(absi(strokes[seat] - played) <= (0 if jitter == 0 else maxi(played / 20, 1)),
				"Every stroke is told once %s (%d of %d)" % [label, strokes[seat], played])
		check(absi(bounces[seat] - bounced) <= (0 if jitter == 0 else maxi(bounced / 20, 1)),
				"And every bounce %s (%d of %d)" % [label, bounces[seat], bounced])
		check_eq(points[seat], play.game.score[0] + play.game.score[1], "No point replayed")
		check(clients[seat].delay_ms > 0 and play.ack[seat] > 0, "Round trip and input acknowledgement")
		check(worst[seat] < 0.3, "The ball on show does not jump %s (%.2f m)" % [label, worst[seat]])
		if rtt <= 150:
			check(on_time[seat] < 0.2, "Nor is it far from the ball the player strikes %s (%.2f m)" % [label, on_time[seat]])
	check(early > 0, "Send contacts before the next periodic snapshot")
	check(packets <= play.frame / 2.0, "Snapshots stay below 30 per second on average")
	print("Table tennis RTT %d ms jitter %d: %s, %d ticks, %d strokes (told %s), worst step %.2f %.2f m, off at own stroke %.2f %.2f m, snapshots/s %.1f"
			% [rtt, jitter, play.game.score, play.game.tick, played, strokes, worst[0], worst[1], on_time[0], on_time[1], packets * 60.0 / play.frame])
