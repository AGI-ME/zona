extends SceneTree
# headless-запис реального міксу: --script res://tools/test_mix.gd -- --mix=0:6,3:10
func _initialize(): _go()
func _go():
	var main = load("res://main.tscn").instantiate(); root.add_child(main)
	var G = root.get_node("G")
	while not (G.game and G.game.ready_done): await process_frame
	var spec := "0:5,3:9"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mix="): spec = a.trim_prefix("--mix=")
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec)
	for it in spec.split(","):
		var m := int(it.split(":")[0]); var sec := float(it.split(":")[1])
		G.game.jump(m); rec.set_recording_active(true)
		var t0 := Time.get_ticks_msec(); var k := 0
		while Time.get_ticks_msec()-t0 < sec*1000.0:
			await process_frame
			var t := (Time.get_ticks_msec()-t0)/1000.0
			if m == 3 and t > 2.0+k*1.1 and k < 4: k += 1; G.sfx.play("shot_rifle"); G.make_noise(Vector3(13, 1, 0), 80)
			if m == 0 and t > 2.0+k*0.55 and k < 5: k += 1; G.sfx.play("step_mud", null, 0.0)
			if m == 2 and t > 2.0+k*0.55 and k < 5: k += 1; G.sfx.play("step_grass", null, 0.0)
		rec.set_recording_active(false)
		var w = rec.get_recording()
		if w: w.save_to_wav(OS.get_environment("TEMP")+"/mokryi_mix_%d.wav" % m); print("записано ", m, " ", w.get_length())
		var act := []
		for l in G.sfx._loops: act.append("%s %.0f %s" % [l.name, l.p.volume_db, "пауза" if l.p.stream_paused else ""])
		print("  цикли: ", act)
	quit()
