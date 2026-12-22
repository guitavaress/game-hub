extends SceneTree
## Teste do começo em casa (Fase 9.3), forçando a abertura mesmo sem janela:
##   - o jogador nasce dentro de casa, com a tela "GAME HUB" por um instante;
##   - logo depois anda pela casa, com a tela clara, enquanto a cidade monta;
##   - a saída fica trancada mostrando "Montando a cidade… N%": a porta da rua
##     até a casa chegar ao endereço e, na torre (23.4), o elevador até o fim;
##   - a busca e o mapa não abrem enquanto a cidade monta (o menu Esc abre);
##   - quando a cidade fica pronta, a porta e o elevador destrancam;
##   - imprime o pior quadro durante a montagem, com a biblioteca de verdade
##     e com 200 jogos falsos (tests/fake_library.gd);
##   - quando a cidade fica pronta, aparece "A cidade está pronta" (Fase 10.7).
## Guarda o config.cfg antes e devolve no fim (o cartão de controles da
## primeira vez fica marcado como visto, para não segurar os avisos).

const CONFIG := "user://config.cfg"
const FAKE_COUNT := 200

var failures := 0
var backup := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	backup = FileAccess.get_file_as_string(CONFIG)
	await process_frame
	root.get_node("AppConfig").set_seen_controls_hint(true)
	# A casa no padrão (o giro de quem nasce depende da disposição dos móveis).
	for setter in ["set_home_theme", "set_home_layout", "set_home_wall_color", "set_home_neon_color"]:
		root.get_node("AppConfig").call(setter, "")
	print("\n===== biblioteca de verdade =====")
	await _start_city()
	print("\n===== %d jogos falsos =====" % FAKE_COUNT)
	var library_script: GDScript = load("res://tests/fake_library.gd")
	library_script.install(root, FAKE_COUNT)
	await _start_city()
	var file := FileAccess.open(CONFIG, FileAccess.WRITE)
	file.store_string(backup)
	file.close()
	_check("config.cfg restaurado", FileAccess.get_file_as_string(CONFIG) == backup)
	print("\nRESULTADO: %s" % ("TUDO OK" if failures == 0 else "%d FALHA(S)" % failures))
	quit()


## A saída de casa está trancada? A porta da rua, ou, na torre (23.4), o
## elevador (a porta abre assim que a casa chega ao endereço).
func _exit_locked(city: Node, door) -> bool:
	if not door.is_open():
		return true
	var tower = city.get_home_tower()
	return tower != null and tower.get_elevator().is_locked() \
			and tower.get_elevator().locked_reason.begins_with("Montando a cidade")


## Monta a cidade com a abertura ligada, confere tudo e mede os quadros.
func _start_city() -> void:
	var fade = root.get_node("ScreenFade")
	var city: Node = load("res://worlds/city/city.tscn").instantiate()
	city.play_intro = true
	var started_us := Time.get_ticks_usec()
	var ready_at := [-1]
	city.city_ready.connect(func() -> void: ready_at[0] = Time.get_ticks_usec())
	root.add_child(city)
	# O "em casa" é conferido AQUI, logo depois do add_child e antes de qualquer
	# quadro. Depois de 1 quadro de física, a área da casa (body_entered) já
	# teria ligado o "em casa" e esconderia um _open_at_home que esquecesse dele.
	# Fase 23.5: a câmera fica com os atributos da cidade (sem os dela), e o "em
	# casa" esconde as placas e liga a oclusão.
	var first_player = city.get_node("Player")
	var first_camera: Camera3D = first_player.get_node("Head/Camera3D")
	var first_attributes: CameraAttributes = first_camera.attributes
	var first_signs_hidden: bool = first_camera.cull_mask & DistrictSign.RENDER_LAYER_MASK == 0
	var first_occlusion: bool = first_camera.get_viewport().use_occlusion_culling
	await process_frame
	await process_frame

	var player = city.get_node("Player")
	var home = city.get_home()
	var door = home.get_front_door()
	print("== começo: dentro de casa, com a tela GAME HUB ==")
	_check("nasceu no ponto de nascer da casa",
			player.global_position.distance_to(home.get_spawn_transform().origin) < 0.5)
	_check("está em casa (ambiente da casa)", player.is_indoors())
	# Desde o primeiro quadro (lido logo depois do add_child, lá em cima).
	_check("desde o add_child: em casa, com os atributos da cidade (23.5), sem placas e com oclusão",
			first_attributes == null and first_signs_hidden and first_occlusion)
	var forward: Vector3 = -player.global_basis.z
	var from_north := absf(rad_to_deg(Vector2(forward.x, forward.z).angle_to(Vector2(0.0, -1.0))))
	_check("entre a janela e a estante (%.0f° do norte para o oeste)" % from_north,
			forward.x < 0.0 and from_north > 20.0 and from_north < 50.0)
	_check("tela GAME HUB visível, parado e sem HUD",
			fade.is_splash_visible() and player.in_intro and not player.get_hud().visible)
	_check("a porta da rua está trancada, com o progresso",
			not door.is_open() and door.locked_reason.begins_with("Montando a cidade"))
	_check("a cidade ainda não está pronta", not city.is_city_ready())

	# Acompanha a montagem quadro a quadro: pior quadro e o que a porta diz.
	var worst_us := 0
	var frames := 0
	var last_us := Time.get_ticks_usec()
	var saw_percent := false
	var saw_elevator_percent := false
	var checked_free := false
	while ready_at[0] == -1 and Time.get_ticks_usec() - started_us < 60_000_000:
		await process_frame
		var now := Time.get_ticks_usec()
		worst_us = maxi(worst_us, now - last_us)
		last_us = now
		frames += 1
		if door.locked_reason.contains("%"):
			saw_percent = true
		var tower = city.get_home_tower()
		if tower != null and tower.get_elevator().locked_reason.contains("%"):
			saw_elevator_percent = true
		if not checked_free and not player.in_intro and ready_at[0] == -1:
			checked_free = true
			print("== a tela sumiu e a cidade ainda monta ==")
			# A tela GAME HUB termina de sumir (0,4 s). Espera até 3 s por ela, e
			# não um tempo fixo: num quadro comprido da montagem, o relógio do
			# teste vencia antes de a animação da tela andar naquele quadro.
			var fade_deadline := Time.get_ticks_msec() + 3000
			while (fade.is_splash_visible() or fade.get_amount() >= 0.01) \
					and Time.get_ticks_msec() < fade_deadline:
				await process_frame
			_check("tela clara, HUD de volta, jogador anda",
					not fade.is_splash_visible() and fade.get_amount() < 0.01
					and player.get_hud().visible and player.is_physics_processing())
			if ready_at[0] == -1:
				_check("a busca não abre com a cidade montando", not player.get_game_search().can_open())
				_check("o mapa não abre com a cidade montando", not player.get_world_map().can_open())
				_check("o menu de pausa abre", player.get_pause_menu().can_open())
				_check("a saída continua trancada (a porta, ou o elevador da torre)", _exit_locked(city, door))
			else:
				print("   (a cidade ficou pronta antes da tela sumir: sem conferir a montagem)")
			last_us = Time.get_ticks_usec()

	var seconds: float = (ready_at[0] - started_us) / 1_000_000.0
	print("   cidade pronta em %.2f s, %d quadros, pior quadro %.1f ms" % [seconds, frames, worst_us / 1000.0])
	_check("a cidade ficou pronta", city.is_city_ready())
	_check("a porta mostrou a porcentagem", saw_percent)
	_check("a porta destrancou", door.is_open() and door.locked_reason.is_empty())
	var ready_tower = city.get_home_tower()
	_check("o loft mora na torre, e o elevador destrancou", ready_tower != null
			and not ready_tower.get_elevator().is_locked())
	_check("o painel do elevador mostrou a porcentagem", saw_elevator_percent)
	_check("busca liberada", not player.world_loading)
	_check("o jogador continua em casa", player.is_indoors())
	await create_timer(1.0).timeout  # a tela GAME HUB some aos ~1,2 s
	_check("tela GAME HUB sumiu", not fade.is_splash_visible())
	_check("busca abre com a cidade pronta", player.get_game_search().can_open())
	_check("prédio do Balatro existe (se instalado)", city.has_node("Building_2379780")
			or root.get_node("SteamLibrary").get_game(2379780) == null)
	print("   avisos do começo: ", player.get_hud().get_messages())
	var jingle_hud = player.get_hud()
	_check("o jingle toca no canal Música", jingle_hud._sound.bus == &"Música" and jingle_hud._sound.stream == city.CITY_READY_SOUND)
	_check("aviso \"A cidade está pronta\"",
			Array(player.get_hud().get_messages()).any(func(m: String) -> bool: return m.begins_with("A cidade está pronta")))
	city.queue_free()
	await process_frame
	await process_frame


func _check(label: String, ok: bool) -> void:
	print("  [%s] %s" % ["ok" if ok else "FALHOU", label])
	if not ok:
		failures += 1
