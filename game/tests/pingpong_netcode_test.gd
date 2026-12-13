extends SceneTreeTest
## godot --headless --path game --script res://tests/pingpong_netcode_test.gd
const EASY: PingpongAIParams = preload("res://data/minigames/pingpong/ai_easy.tres")


func run_tests() -> void:
	_timers()
	_bursts()
	for rtt: int in [30, 80, 150, 250]:
		_link(rtt)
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


func _bursts() -> void:
	var play := PingpongServerMatch.new(2, 0)
	play.countdown = 0
	play.input(1, 1, 0, PingpongInput.pack(-0.5, 1.5))
	play.step()
	for seq in range(2, 9):
		play.input(1, seq, 1, PingpongInput.pack(0.6, 1.5, seq == 2))
	play.step()
	check_eq(play.ack[1], 7, "Only the latest two samples survive a burst")
	check_eq(play.game.paddles[1].velocity, Vector3.ZERO, "No false swing when the fresh sample was dropped")
	play.step()
	check_eq(play.ack[1], 8, "Caught up within one frame at 30 FPS")
	play.input(1, 9, 3, play.last[1])
	play.input(1, 10, 3, PingpongInput.pack(0.4, 1.5))
	play.step()
	check_eq(play.ack[1], 10, "A stationary duplicate never queues a fresh move")
	play.input(1, 11, 4, PingpongInput.pack(-0.2, 1.5))
	play.input(1, 12, 4, PingpongInput.pack(0.2, 1.5))
	play.step()
	check_eq(play.ack[1], 11, "Keep distinct swing samples")
	var client := PingpongMatchClient.new(1, play.snapshot(1))
	client.send_input = func(_id: int, _seq: int, _tick: int, _input: int) -> void: pass
	for i in 14:
		client.advance(play.last[1])
	check(client.slow_connection() and not client.stalled, "Warn before freezing on a stall")
	play.step()
	client.snapshot(play.snapshot(1))
	check(not client.slow_connection(), "A fresh snapshot clears a gap warning")


func _link(rtt: int) -> void:
	var play := PingpongServerMatch.new(1, 0)
	play.countdown = 0
	var clients: Array[PingpongMatchClient] = []
	var bots: Array[PingpongAI] = []
	var up: Array[Array] = [[], []]
	var down: Array[Array] = [[], []]
	var delay := roundi(rtt * 0.03)
	var counts := [0, 0]
	var points := [0, 0]
	var contacts := 0
	var early := 0
	var ticks_saved := 0
	var packets := 0
	for seat in 2:
		var client := PingpongMatchClient.new(seat, play.snapshot(seat))
		clients.append(client)
		bots.append(PingpongAI.new(seat, PingpongServerMatch.PARAMS, EASY, 130 + seat))
		client.send_input = func(_id: int, seq: int, tick: int, input: int) -> void:
			up[seat].append([play.frame + delay + int(seq % 17 == 0) * 2, seq, tick, input])
		client.confirmed.connect(func(hits: PackedFloat32Array) -> void: counts[seat] += hits.size())
		client.point.connect(func(_who: int, _why: StringName) -> void: points[seat] += 1)
	for i in 18000:
		if play.game.is_over():
			break
		for seat in 2:
			var client := clients[seat]
			while not down[seat].is_empty() and down[seat][0][0] <= i:
				var state: Dictionary = down[seat].pop_front()[1]
				client.snapshot(state)
				client.snapshot(state)
			client.advance(bots[seat].input(client.game))
			while not up[seat].is_empty() and up[seat][0][0] <= i:
				var move: Array = up[seat].pop_front()
				play.input(seat, move[1], move[2], move[3])
		play.step()
		contacts += play.hits.size()
		if play.snapshot_due:
			packets += 1
			if not play.hits.is_empty() and play.frame % 3 != 0:
				early += 1
				ticks_saved += 3 - play.frame % 3
			for seat in 2:
				down[seat].append([i + delay + (4 if i % 33 == 2 else 0), play.snapshot(seat)])
	check(play.game.is_over() and play.ending.is_empty(), "A complete match at %d ms RTT" % rtt)
	for seat in 2:
		for packet: Array in down[seat]:
			clients[seat].snapshot(packet[1])
		check_eq(clients[seat].game.score, play.game.score, "Final score converged")
		check_eq(counts[seat], contacts, "Every confirmed impact once")
		check_eq(points[seat], play.game.score[0] + play.game.score[1], "No point replayed")
		check(clients[seat].delay_ms > 0 and play.ack[seat] > 0, "Round trip and input acknowledgement")
	check(early > 0 and ticks_saved >= early, "Send contacts before the next periodic snapshot")
	check(packets <= play.frame / 2.0, "Snapshots stay below 30 per second on average")
	print("Fast contacts %d, ticks saved %d, snapshots/s %.1f" % [early, ticks_saved, packets * 60.0 / play.frame])
	print("Table tennis RTT %d ms: %s, %d ticks, %d contacts" % [rtt, play.game.score, play.game.tick, contacts / PingpongSim.HIT_SIZE])
