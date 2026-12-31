extends Cutscene
# Тло головного меню: світанок над дорогою до Глухої Вільхи. Ліворуч лежить назва й меню,
# праворуч унизу конверт, тож цікаве тримаємо правіше від середини й вище.
func _setup() -> void:
	if Game.env: Game.env.set_mood("dawn", 0.0)
	hand = 0.003
	Sfx.ambience({"amb_wind": -12.0, "amb_forest": -12.0, "amb_rain": -24.0}, 2.0)
	_loop()

func _loop() -> void:
	var first := not Cfg.args.has("cin_t2")
	while alive():
		if first:
			await _road()
		first = true
		if not alive(): return
		# поштова скринька з дротами проти неба, за нею вогнище
		shot([[0.0, Vector3(3.5, 0.7, 98.3), Vector3(4.15, 1.1, 95.6), 42.0], [40.0, Vector3(4.0, 0.8, 98.0), Vector3(4.3, 1.15, 95.6), 40.0]])
		await wait(40.0)

func _road() -> void:
	# мокра дорога веде праворуч угору: зупинка, вогнище, світанок за деревами
	shot([[0.0, Vector3(-3.4, 0.55, 109.0), Vector3(4.5, 2.3, 88.0), 44.0], [40.0, Vector3(-2.7, 0.8, 106.6), Vector3(4.8, 2.5, 88.0), 42.0]])
	await wait(40.0)
