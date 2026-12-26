extends SceneTree

func _initialize():
	go.call_deferred()

func go():
	var m = preload("morning_music.gd").new()
	root.add_child(m)
	await process_frame
	var v = m.vesper
	assert(v.voices.size()==4)
	for i in 4:
		var s = v.voices[i].stream
		assert(s.loop_mode == AudioStreamWAV.LOOP_FORWARD)
		assert(s.loop_end==roundi(s.get_length()*s.mix_rate))
	m.advance(.02,50.,8000.,false)
	assert(m.visit.playing and m.hill.playing and m.hill.volume_db < -80.)
	assert(m.visit.stream.loop_end==m.hill.stream.loop_end)
	m.advance(.02,51.,14750.,false)
	assert(m.visit.volume_db < -80. and m.hill.volume_db == m.LEVEL_DB)
	print("flower hill harp-free mix ",m.hill.volume_db)
	m.phase=m.Phase.FAREWELL
	m.farewell.play(m.HANDOFF-.18)
	for i in 40:
		m.advance(.02,60.,15000.,true)
		await create_timer(.02).timeout
	assert(v.current==0 and v.voices[0].playing)
	print("farewell to return ",v.current)
	for point in [17600.,23100.,25800.]:
		var prior=v.current
		var timeout=Time.get_ticks_msec()+3600
		while v.current==prior and Time.get_ticks_msec()<timeout:
			m.advance(.02,70.,point,true)
			await create_timer(.02).timeout
		assert(v.current==prior+1 and v.voices[v.current].playing)
		for i in 18:
			m.advance(.02,80.,point,true)
			await create_timer(.02).timeout
		assert(not v.voices[prior].playing)
		print("handoff ",v.current," ",v.voices[v.current].volume_db)
	m.advance(.02,80.,15200.,true)
	assert(v.current==3)
	for i in 25:m.indoors(.02)
	assert(v.voices[3].playing and v.voices[3].volume_db > -8.)
	for i in 45:m.indoors(.02)
	assert(v.voices[3].volume_db < -12.)
	m.back_outside()
	for i in 60:m.advance(.02,80.,26900.,true)
	assert(v.voices[3].volume_db==v.LEVEL_DB)
	for i in 135:m.indoors(.02)
	assert(not m.farewell.playing and m.presence()==0.)
	for p in v.voices:assert(not p.playing)
	m.back_outside()
	m.advance(.02,80.,26900.,true)
	assert(v.current==3)
	v.voices[3].seek(v.voices[3].stream.get_length()-.36)
	for i in 60: m.advance(.02,80.,26900.,true)
	await create_timer(.55).timeout
	m.advance(.02,80.,26900.,true)
	assert(v.voices[3].playing and v.voices[3].get_playback_position()<1.)
	assert(v.voices[3].volume_db==v.LEVEL_DB)
	print("porch loop ",v.voices[3].get_playback_position())
	m.reset_for_travel(false)
	assert(m.phase==m.Phase.MEADOW and v.current==-1)
	print("VESPER OK, door fade, porch loop, reset")
	await create_timer(.15).timeout
	m.queue_free()
	await process_frame
	quit()

