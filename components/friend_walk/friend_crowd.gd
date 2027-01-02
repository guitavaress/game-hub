class_name FriendCrowd
extends Node3D
## O DONO DOS CORPOS DOS AMIGOS (Fase 27.5): onde cada amigo está agora, e para onde vai. A cidade
## cria um só. Cada amigo online tem um corpo (FriendNpc), do momento em que entra até sair.
##
## O QUE SE PERGUNTA A ELE, pelo grupo "friend_crowd":
##   crowd.where_is(steam_id)        o ponto (no mundo) em que ele está; Vector3.INF = não está
##   crowd.hold(steam_id, 120.0)     ele para e espera (s); 0 o solta. false = não está aqui
##   crowd.body_of(steam_id)         o FriendNpc dele; null = não está
## Quem monta o mundo entrega os lugares (setup) e avisa quando as portas mudam (ask_again).
## O resto é interno.
##
## A VERDADE É UMA PERGUNTA. A cada aviso, venha de onde vier, ele pergunta "como está agora?" e
## vale a primeira resposta que servir (_ask):
##   escondido ou offline      → não tem corpo (o FriendsService já os tira)
##   joga algo com porta       → na porta
##   ausente                   → sentado; sem banco livre, em pé (de cabeça baixa, o FriendNpc)
##   jogou uma categoria que um lugar pede (FriendPlace.categories) → passeia lá
##   o resto                   → no lugar de todos; se ele encheu, em outro; se tudo encheu,
##                               parado num ponto de sobra
## Se a resposta é a mesma de antes, nada acontece: nenhum corpo novo, nenhum destino novo.
##
## E COMO SE VAI DAQUI ATÉ LÁ é outra pergunta só (_send), feita de onde ele estiver: andando,
## sentado, na porta ou já sumindo. A pé, se há caminho e a porta fica a até WALKS_TO_DOOR; senão, some
## aos poucos e surge lá (_land). Para uma porta com caminho, surge uns metros antes e anda o
## resto. Quem chegou tarde à notícia (o hub abriu, ou dormia) não encena nada: já aparece lá.
##
## Ele não conhece a vila, a praça nem o castelo: só o FriendPlace, e as portas, que são os nós do
## grupo "friend_door" (has_game(app_id) e friend_spot_at(n)).
##
## A DUPLA (27.9). Uma por vez: dois que passeiam no mesmo lugar, sem jogar e sem estar ausentes,
## vão andando até uma parada de dupla, se alternam entre falar e ouvir, e depois seguem. Só ela vai
## a essas paradas. Se um dos dois começa a jogar, sai, fica ausente ou some, o outro segue.
##
## OS PASSOS (27.9) são daqui, e não de cada amigo: só os STEP_VOICES que andam mais perto de você
## soam, com o chão que o jogador ouviria ali (a marca "footstep").
##
## NINGUÉM FICA PRESO. O FriendSteps conta há quanto tempo alguém quer andar e não sai do lugar.
## Aos GIVE_UP segundos ele escolhe outro caminho que esteja livre. Aos LAST_RESORT, esteja como
## estiver, some aos poucos e reaparece na parada dele. Como a conta só zera quando ele anda um
## metro ou chega, não há arranjo de gente que segure alguém mais que isso.

const GROUP: StringName = &"friend_crowd"
const DOORS: StringName = &"friend_door"
## Acima disto, fica quem está jogando e, depois, a ordem do SteamID.
const MOST: int = 56
## Quantos andam ao mesmo tempo, por qualidade gráfica.
const WALKING: Dictionary[String, int] = {"leve": 4, "media": 8, "alta": 12}
## E no máximo um a cada tanto de rua (m): oito dando a volta juntos na praça não é passeio.
const STREET_EACH: float = 8.0
## De quanto em quanto tempo se vê de quem é a vez (s).
const TURNS_EVERY: float = 0.25
## Quanto (s) se fica em cada parada, de um a outro, e na primeira de todas.
const RESTS: Dictionary[FriendPlace.Kind, Vector2] = {FriendPlace.Kind.BENCH: Vector2(20.0, 50.0),
		FriendPlace.Kind.VIEW: Vector2(12.0, 28.0), FriendPlace.Kind.PAIR: Vector2(8.0, 20.0),
		FriendPlace.Kind.STAND: Vector2(6.0, 20.0)}
const FIRST_REST: Vector2 = Vector2(1.0, 14.0)
## O gosto por cada parada na hora de escolher. Quem passeia sozinho não anda até a de dupla: ela só
## é dada, já pronto, a quem chega e não tem outra.
const TASTE: Dictionary[FriendPlace.Kind, float] = {FriendPlace.Kind.BENCH: 3.0, FriendPlace.Kind.VIEW: 2.0,
		FriendPlace.Kind.PAIR: 0.1, FriendPlace.Kind.STAND: 1.0}
## Entre quantas paradas livres ele escolhe, e o passeio que vale a pena (m).
const CHOICES: int = 4
const STROLL: Vector2 = Vector2(8.0, 90.0)
## Num lugar que dá a volta: a parte dela que já é um passeio (menos que meia volta).
const LAP: float = 0.4
## A que distância (m) de uma parada ainda se está saindo dela.
const DOORSTEP: float = 2.2
## Se nenhum caminho serve, tenta de novo daqui a tanto (s).
const TRY_AGAIN: float = 3.0
const GIVE_UP: float = 5.0
const LAST_RESORT: float = 14.0
## Até uma porta a esta distância, pelo caminho (m), ele vai andando.
const WALKS_TO_DOOR: float = 40.0
## De mais longe, surge a tantos metros dela. Se há alguém ali, tenta os outros.
const APPEARS_BEFORE: Array[float] = [15.0, 18.0, 12.0]
## Quem vai surgir procura um lugar a mais disto de você (m).
const SHY: float = 4.0
## E espera passar quem vem andando: a folga (m), a mais que a de quem está parado.
const PASSING: float = 0.6
## Quanto você é mais largo que um amigo (m): ele para antes de encostar em você.
const PLAYER_GIRTH: float = 0.16
## O passo de cada um: até este tanto mais lento ou mais rápido.
const PACE_SPREAD: float = 0.08
## A DUPLA (s): a primeira, quanto dura a conversa, o intervalo até a próxima, a vez de cada um
## falar, e quanto o primeiro a chegar espera o outro.
const FIRST_CHAT: Vector2 = Vector2(5.0, 20.0)
const CHAT_FOR: Vector2 = Vector2(20.0, 45.0)
const CHAT_AFTER: Vector2 = Vector2(10.0, 30.0)
const CHAT_TURN: Vector2 = Vector2(3.0, 6.0)
const CHAT_WAIT: float = 60.0
## Até onde, a pé (m), se chama alguém para conversar.
const CHAT_WALK: float = 40.0
## Os passos: quantos soam juntos, até que distância (m) de você, e o volume (dB; o seu é -8).
const STEP_VOICES: int = 3
const STEP_HEAR: float = 9.0
const STEP_VOLUME: float = -16.0

enum Kind { DOOR, SEAT, STROLL, SPARE }


## O LUGAR DE UMA PESSOA numa parada. "held_by" = o SteamID de quem está nele, ou a caminho.
class Berth extends RefCounted:
	var place: FriendPlace
	var stop: FriendPlace.Stop
	var index: int = 0
	var held_by: String = ""

	func spot() -> Transform3D:
		return stop.spots[index]

	func entry() -> Vector3:
		return stop.entries[index]


## A RESPOSTA de "onde ele deve estar?".
class Answer extends RefCounted:
	var kind: Kind = Kind.STROLL
	## Na porta: o nó dela, que pode ser de vários jogos (a estante). Passeando ou sentado: o lugar.
	var door: Node3D = null
	var place: FriendPlace = null


class Person extends RefCounted:
	var steam_id: String = ""
	var npc: FriendNpc
	var walker: FriendSteps.Walker = FriendSteps.Walker.new()
	var answer: Answer
	## O lugar dele: a parada, ou o número na porta ou nos pontos de sobra, e onde isso é.
	var berth: Berth = null
	var number: int = -1
	var home: Transform3D = Transform3D.IDENTITY
	## O lugar por cujos caminhos ele pode andar agora (null = está fora deles: a grade, a sobra).
	var place: FriendPlace = null
	## Quanto ainda descansa, e quanto ainda espera por alguém (s).
	var rest: float = 0.0
	var hold: float = 0.0
	## Passou da conta de quem anda ao mesmo tempo: espera a vez onde está.
	var waits_turn: bool = false
	## Está sumindo para mudar de lugar, ou para ir embora.
	var is_moving: bool = false
	var is_leaving: bool = false
	## Sai andando até a saída do lugar (ex.: um arco do centro) antes de sumir para a porta.
	var is_exiting: bool = false
	## Já devia estar lá: não encena a chegada.
	var is_late: bool = false
	## Num lugar que dá a volta: para que lado ele vai (1 ou -1).
	var way: float = 1.0

	func is_going() -> bool:
		return walker.act != FriendSteps.Act.STILL

	func is_home() -> bool:
		return not is_going() and FriendCrowd._is_near(walker.place(), home)


## O sorteio do passeio, para os testes repetirem o mesmo.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Quantos passos de amigo já soaram (os testes contam).
var steps_played: int = 0

var _places: Array[FriendPlace] = []
var _berths: Array[Berth] = []
## Onde fica quem não coube em lugar nenhum: spare(número) -> Transform3D, no mundo.
var _spare: Callable
var _people: Dictionary[String, Person] = {}
## O personagem de cada um (Avatars.cast_friends): quem está não troca de corpo.
var _cast: Dictionary[String, String] = {}
var _steps: FriendSteps = FriendSteps.new()
var _you: FriendSteps.Someone = FriendSteps.Someone.new()
var _crew: Dictionary[CrewRobot, FriendSteps.Someone] = {}
var _dogs: Dictionary[Dog, FriendSteps.Someone] = {}
var _next_rank: int = 0
var _turns_in: float = 0.0
## Quanto falta (s) para as notícias voltarem a ser encenadas. O hub abre sem saber de ninguém: a
## primeira notícia, quando vier, conta o que já era assim.
var _catch_up: float = INF
## O tempo (s) que passou desde a última conta, com todos longe.
var _owed: float = 0.0
## A dupla: os dois (vazio = nenhuma), a parada, se já conversam, quanto falta (a espera ou a
## conversa), quem fala, quando troca, e quanto falta para a próxima.
var _pair: Array[Person] = []
var _pair_stop: FriendPlace.Stop
var _chatting: bool = false
var _chat_left: float = 0.0
var _talker: int = 0
var _swap_in: float = 0.0
var _chat_in: float = 0.0
var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice: int = 0


## Chame antes do add_child. O primeiro lugar é o de quem não tem outro.
func setup(places: Array[FriendPlace], spare: Callable) -> void:
	_spare = spare
	_places = places
	for place: FriendPlace in places:
		for stop: FriendPlace.Stop in place.stops:
			for i: int in stop.spots.size():
				var berth := Berth.new()
				berth.place = place
				berth.stop = stop
				berth.index = i
				_berths.append(berth)


func _ready() -> void:
	add_to_group(GROUP)
	rng.randomize()
	_chat_in = rng.randf_range(FIRST_CHAT.x, FIRST_CHAT.y)
	for i: int in STEP_VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = &"Passos"
		voice.volume_db = STEP_VOLUME
		voice.unit_size = 3.0
		voice.max_distance = STEP_HEAR + 3.0
		add_child(voice)
		_voices.append(voice)
	_you.girth = PLAYER_GIRTH
	FriendsService.friends_changed.connect(_on_news)
	FriendRecents.changed.connect(ask_again)
	HubWindow.woke_up.connect(_on_woke_up)
	AppConfig.settings_changed.connect(_on_setting_changed)
	ask_again()
	if not _people.is_empty():
		_catch_up = 0.0


## COM TODOS LONGE, a conta de todos espera juntar quase um passo inteiro (FriendSteps.LONGEST), como num
## computador a 30 quadros por segundo. Alguém chegou perto da câmera: já neste quadro, volta a ser a cada um.
func _process(delta: float) -> void:
	_owed += delta
	if _owed + delta <= FriendSteps.LONGEST and _is_far():
		return
	advance(_owed)
	_owed = 0.0


## Nenhum amigo perto da câmera?
func _is_far() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and _people.values().all(func(person: Person) -> bool: return _is_beyond(camera, person))


static func _is_beyond(camera: Camera3D, person: Person) -> bool:
	return camera.global_position.distance_squared_to(person.walker.spot) > FriendNpc.STILL_BEYOND * FriendNpc.STILL_BEYOND


# --- O que se pergunta -------------------------------------------------------------

func where_is(steam_id: String) -> Vector3:
	var person := _here(steam_id)
	if person == null:
		return Vector3.INF
	return person.home.origin if person.is_moving else person.walker.spot


## O destino de agora deste amigo (Vector3.INF = não está aqui).
func home_of(steam_id: String) -> Vector3:
	var person := _here(steam_id)
	return person.home.origin if person != null else Vector3.INF


## Ele tem um motivo novo para sair daqui (mudou de destino, ou ficou ausente em pé com banco livre)?
func wants_to_leave(steam_id: String, saved_home: Vector3) -> bool:
	var person := _here(steam_id)
	if person == null:
		return true
	if person.home.origin.distance_to(saved_home) >= 0.5:
		return true
	if person.answer.kind == Kind.SEAT and person.berth != null and person.berth.stop.seat == 0.0:
		return _berths.any(func(berth: Berth) -> bool:
				return berth.place == person.answer.place and berth.stop.seat > 0.0 and berth.held_by.is_empty())
	return false


func body_of(steam_id: String) -> FriendNpc:
	var person := _here(steam_id)
	return person.npc if person != null else null


## Ele termina o passo e fica onde está. Um status novo ainda o leva embora, se ele tem de sumir para
## ir; se dá para ir andando, espera ser solto.
func hold(steam_id: String, seconds: float) -> bool:
	var person := _here(steam_id)
	if person == null:
		return false
	_set_hold(person, maxf(seconds, 0.0))
	person.walker.is_paused = person.hold > 0.0 or person.waits_turn
	return true


## Segurado no caminho, ele se virou para quem o parou (_show_pose): solto, sai daí, sem tranco.
func _set_hold(person: Person, seconds: float) -> void:
	if person.hold > 0.0 and seconds == 0.0 and person.is_going():
		person.walker.yaw = person.npc.take_turn()
	person.hold = seconds


func _here(steam_id: String) -> Person:
	var person: Person = _people.get(steam_id)
	return person if person != null and not person.is_leaving else null


# --- As notícias ---------------------------------------------------------------------

## Algo mudou no mundo (uma casa trocou de morador, a torre saiu da praça): pergunta de novo.
func ask_again() -> void:
	if not HubWindow.is_sleeping:  # dormindo, espera acordar
		_ask()


func _on_news() -> void:
	if HubWindow.is_sleeping:
		return
	_ask()
	_catch_up = 0.0


## Ao acordar, ninguém está no meio do caminho: cada um já está no lugar dele. Quem mudou aparece lá
## assim que o ponto estiver livre: você pode estar bem ali.
func _on_woke_up() -> void:
	_catch_up = INF  # a primeira notícia ainda conta o que mudou com o hub dormindo, venha quando vier
	_ask()
	for person: Person in _people.values():
		if person.is_leaving:
			_remove(person)
	_look_around(0.0)
	for person: Person in _people.values():
		if person.is_moving or not person.is_home():
			_place_now(person)
			if _steps.is_clear(person.home.origin, person.walker):
				person.npc.fade_in()
			else:
				person.npc.vanish()  # você parou bem ali: ele espera sem corpo


func _on_setting_changed(section: String, key: String) -> void:
	if section == "video" and key == "quality":
		_give_turns()


# --- A pergunta -------------------------------------------------------------------------

## Como está cada amigo agora?
func _ask() -> void:
	var is_late := _catch_up > 0.0
	if is_late:
		_look_around(0.0)  # ainda não olhou, ou faz tempo
	var online := _the_ones_who_fit()
	var ids: Array[String] = []
	for friend: SteamFriend in online:
		ids.append(friend.steam_id)
	_cast = Avatars.cast_friends(ids, _cast)

	for steam_id: String in _people.keys():
		if not ids.has(steam_id):
			_say_goodbye(_people[steam_id])
	var answers := _answers(online)
	# Primeiro saem todos os que mudam, e só depois se escolhe: uma vaga que abre já vale.
	var moved: Array[Person] = []
	for friend: SteamFriend in online:
		var answer := answers[friend.steam_id]
		var person: Person = _people.get(friend.steam_id)
		if person == null:
			person = _welcome(friend)
			moved.append(person)
		else:
			person.npc.friend = friend
			if person.is_leaving or not _is_same(person, answer):
				moved.append(person)
		person.answer = answer
		if person in moved and not (answer.place != null and person.berth != null and person.berth.place == answer.place):
			_let_go(person)
	for person: Person in moved:
		person.is_late = is_late
		_send(person)
	_turns_in = 0.0  # quem saiu andando pode ter passado da conta


## Os amigos online, até o limite.
func _the_ones_who_fit() -> Array[SteamFriend]:
	var online := FriendsService.get_online_friends()
	if online.size() > MOST:
		online.sort_custom(func(a: SteamFriend, b: SteamFriend) -> bool:
				return a.is_playing() if a.is_playing() != b.is_playing() else a.steam_id < b.steam_id)
		online.resize(MOST)
	return online


## A ordem da verdade, para todos de uma vez: quem cabe em cada lugar depende dos outros.
func _answers(online: Array[SteamFriend]) -> Dictionary[String, Answer]:
	var answers: Dictionary[String, Answer] = {}
	var free: Dictionary[FriendPlace, int] = {}
	var seats: Dictionary[FriendPlace, int] = {}
	for place: FriendPlace in _places:
		free[place] = place.capacity()
	for berth: Berth in _berths:
		if berth.stop.seat > 0.0 and berth.held_by.is_empty():
			seats[berth.place] = seats.get(berth.place, 0) + 1
	var doors: Dictionary[int, Node3D] = {}
	var strollers: Array[SteamFriend] = []
	for friend: SteamFriend in online:
		if friend.game_id > 0 and not doors.has(friend.game_id):
			doors[friend.game_id] = _door_of(friend.game_id)
		var answer := Answer.new()
		answers[friend.steam_id] = answer
		if friend.game_id > 0 and doors[friend.game_id] != null:
			answer.kind = Kind.DOOR
			answer.door = doors[friend.game_id]
		elif friend.status in [SteamFriend.Status.AWAY, SteamFriend.Status.SNOOZE]:
			answer.kind = Kind.SEAT
			answer.place = _bench_for(friend.steam_id, seats, free)
			if answer.place != null:
				free[answer.place] -= 1
			else:
				strollers.append(friend)
		else:
			strollers.append(friend)

	# Cada um no lugar a que tem direito, quem já está nele primeiro; o que sobrar, onde couber.
	for overflow: bool in [false, true]:
		for stays: bool in [true, false]:
			for friend: SteamFriend in strollers:
				var answer := answers[friend.steam_id]
				if answer.place != null:
					continue
				var before := _place_now_of(friend.steam_id)
				for place: FriendPlace in ([before] if stays else free.keys()):
					if place != null and answer.place == null and free[place] > 0 \
							and (overflow or _is_right_place(place, friend.steam_id, free)):
						answer.place = place
						free[place] -= 1
	for friend: SteamFriend in strollers:
		if answers[friend.steam_id].place == null:
			answers[friend.steam_id].kind = Kind.SPARE
	return answers


## Onde o ausente senta: no banco em que já está, no lugar em que está ou a que tem direito,
## ou em qualquer outro com assento e vaga livres.
func _bench_for(steam_id: String, seats: Dictionary[FriendPlace, int], free: Dictionary[FriendPlace, int]) -> FriendPlace:
	var person := _here(steam_id)
	if person != null and person.berth != null and free.get(person.berth.place, 0) > 0:
		# Sentado, fica. Em pé por falta de banco, fica também: a mesma notícia não o muda.
		if person.berth.stop.seat > 0.0 or person.answer.kind == Kind.SEAT:
			return person.berth.place
	var order: Array[FriendPlace] = []
	var current := _place_now_of(steam_id)
	if current != null:
		order.append(current)
	for place: FriendPlace in seats:
		if not place in order and _is_right_place(place, steam_id, free):
			order.append(place)
	for place: FriendPlace in seats:
		if not place in order:
			order.append(place)
	for place: FriendPlace in order:
		if seats.get(place, 0) > 0 and free.get(place, 0) > 0:
			seats[place] -= 1
			return place
	return null


## O primeiro direito dele: o lugar que pede uma categoria que ele jogou ou, sem nenhum, o de todos.
func _is_right_place(place: FriendPlace, steam_id: String, places: Dictionary[FriendPlace, int]) -> bool:
	if not place.categories.is_empty():
		return _played_for(place, steam_id)
	return not places.keys().any(func(other: FriendPlace) -> bool: return _played_for(other, steam_id))


static func _played_for(place: FriendPlace, steam_id: String) -> bool:
	return place.categories.any(func(id: String) -> bool: return FriendRecents.played_category(steam_id, id))


func _place_now_of(steam_id: String) -> FriendPlace:
	var person := _here(steam_id)
	return person.berth.place if person != null and person.berth != null else null


func _door_of(app_id: int) -> Node3D:
	for door: Node in get_tree().get_nodes_in_group(DOORS):
		if not door.is_queued_for_deletion() and door.call(&"has_game", app_id):
			return door as Node3D
	return null


## Ele já está onde a resposta manda?
func _is_same(person: Person, answer: Answer) -> bool:
	var before := person.answer
	if before.kind != answer.kind or before.place != answer.place:
		return false
	match answer.kind:
		Kind.DOOR:
			# A casa do jogo pode ter mudado de lugar; e outro jogo da mesma estante é o mesmo lugar.
			return _is_near(person.home, _door_spot(answer, person.number))
		Kind.SPARE:
			return _is_near(person.home, _spare.call(person.number))
	return true


static func _is_near(a: Transform3D, b: Transform3D) -> bool:
	return a.origin.distance_to(b.origin) < 0.05


static func _door_spot(answer: Answer, number: int) -> Transform3D:
	return answer.door.call(&"friend_spot_at", number)


# --- Entrar, mudar de lugar e sair ------------------------------------------------------------

## O corpo de quem chegou, ainda sem aparecer (veja _show_or_hide).
func _welcome(friend: SteamFriend) -> Person:
	var person := Person.new()
	person.steam_id = friend.steam_id
	person.walker.rank = _next_rank
	_next_rank += 1
	person.walker.pace = FriendSteps.PACE * (1.0 + PACE_SPREAD * (posmod(hash(friend.steam_id), 201) / 100.0 - 1.0))
	person.npc = FriendNpc.new()
	person.npc.friend = friend
	person.npc.character = _cast.get(friend.steam_id, "")
	add_child(person.npc)
	person.npc.vanish()
	person.npc.faded.connect(_on_faded.bind(person))
	_people[friend.steam_id] = person
	return person


func _say_goodbye(person: Person) -> void:
	if person.is_leaving:
		return
	person.is_leaving = true
	person.is_exiting = false
	_let_go(person)
	if person.npc.get_alpha() == 0.0:
		_remove(person)
	else:
		person.npc.fade_out()


func _remove(person: Person) -> void:
	_people.erase(person.steam_id)
	person.npc.queue_free()


## Larga a parada ou o número que era dele.
func _let_go(person: Person) -> void:
	if person.berth != null:
		person.berth.held_by = ""
		person.berth = null
	person.number = -1


## A RESPOSTA MUDOU: como ele vai daqui até lá? A pé, se der; senão, some aos poucos e surge lá. Quem
## já estava sumindo, para mudar de lugar ou ir embora, volta atrás se agora dá para ir a pé.
func _send(person: Person) -> void:
	person.is_leaving = false
	person.waits_turn = false
	person.is_exiting = false
	if person.npc.get_alpha() > 0.0 and not person.is_late and _walks(person):
		person.is_moving = false
		person.npc.fade_in()
		return
	_find_home(person)
	_move(person)


## Dá para ir a pé? Então ele já vai.
func _walks(person: Person) -> bool:
	if person.answer.place == null:
		_find_home(person)
		return _walk_home(person)
	if person.berth == null:
		return _choose_way(person)
	if person.answer.kind == Kind.SEAT and person.berth.stop.seat == 0.0:
		person.rest = 0.0  # vai até um banco na próxima vez dele
	return person.berth.place == person.place


## A pé até o lugar dele (ou até a saída do lugar, para jogos de fora). false = não há caminho,
## ou a porta é longe.
func _walk_home(person: Person) -> bool:
	if person.is_home():
		return true
	if person.place == null or person.answer.kind == Kind.SPARE:
		return false
	var from := _steps.start_of(person.walker)
	var route := person.place.route(from, person.berth.entry() if person.berth != null else person.home.origin)
	if route != null and (person.berth != null or route.length <= WALKS_TO_DOOR):
		person.is_exiting = false
		_set_off(person, route)
		return true
	if person.berth != null or person.answer.kind != Kind.DOOR:
		return false
	var exit_at := person.place.exit_for(person.npc.friend.game_id)
	if not exit_at.is_finite():
		return false
	var exit_route := person.place.route(from, exit_at)
	if exit_route == null or exit_route.length < 0.1:
		return false
	person.is_exiting = true
	_set_off_to(person, exit_route, exit_route.at(exit_route.length, 0.0))
	return true


## Sai por esta rota. Parado com alguém que o segura, só sai, ou se levanta, quando for solto
## (_give_turns).
func _set_off(person: Person, route: FriendPlace.Route) -> void:
	_set_off_to(person, route, person.home)


func _set_off_to(person: Person, route: FriendPlace.Route, goal: Transform3D) -> void:
	if not person.is_going():
		if person.hold > 0.0:
			return
		person.walker.yaw = person.npc.take_turn()
	_steps.go(person.walker, route, goal, person.berth.stop.seat if person.berth != null else 0.0)


## Some daqui para surgir lá.
func _move(person: Person) -> void:
	person.is_exiting = false
	person.is_moving = true
	if person.npc.get_alpha() == 0.0:
		_land(person)
	else:
		person.npc.fade_out()


## Ninguém o vê: ele já pode estar em outro lugar.
func _land(person: Person) -> void:
	if person.is_late or person.answer.kind != Kind.DOOR or not _land_before_door(person):
		_place_now(person)
	person.is_moving = false
	person.is_late = false


## Uns metros antes da porta, pelo caminho, com você longe. false = não há caminho, ou não há onde.
func _land_before_door(person: Person) -> bool:
	var door := person.home.origin
	var place := _place_with(door)
	if place == null:
		return false
	for meters: float in APPEARS_BEFORE:
		var start := place.spot_before(door, meters)
		var route := place.route(start.origin, door)
		if route != null and route.length > SHY and route.length < WALKS_TO_DOOR and _steps.is_clear(start.origin, person.walker) \
				and FriendPlace._flat(start.origin, _you.spot) > SHY:
			_put(person, start, place)
			return true
	return false


func _place_with(point: Vector3) -> FriendPlace:
	for place: FriendPlace in _places:
		if place.holds(point):
			return place
	return null


## Escolhe onde ele vai ficar.
func _find_home(person: Person) -> void:
	match person.answer.kind:
		Kind.DOOR, Kind.SPARE:
			var taken := _people.values().filter(func(other: Person) -> bool:
					return other != person and not other.is_leaving and other.answer.kind == person.answer.kind \
							and other.answer.door == person.answer.door).map(func(other: Person) -> int: return other.number)
			# O primeiro número livre em que não há ninguém: você pode estar parado bem ali.
			for number: int in MOST * 2:
				if number in taken:
					continue
				person.number = number
				person.home = _door_spot(person.answer, number) if person.answer.kind == Kind.DOOR else _spare.call(number)
				if _steps.is_clear(person.home.origin, person.walker):
					break
		_:
			var berth := person.berth
			if berth == null or (person.answer.kind == Kind.SEAT and berth.stop.seat == 0.0):
				var free := _free_berths(person)
				var away := free.filter(func(other: Berth) -> bool: return FriendPlace._flat(other.spot().origin, _you.spot) > SHY)
				if not away.is_empty():
					free = away
				if free.is_empty():
					free = _free_berths(person, false)  # há alguém parado lá: ele espera para aparecer
				if not free.is_empty():
					berth = free[0]
			_take(person, berth)


func _take(person: Person, berth: Berth) -> void:
	_let_go(person)
	person.berth = berth
	berth.held_by = person.steam_id
	person.home = berth.spot()


## As paradas livres do lugar dele, na ordem em que as quer. O ausente quer um banco.
func _free_berths(person: Person, only_clear: bool = true, with_pairs: bool = true) -> Array[Berth]:
	var free: Array[Berth] = []
	var wishes: Dictionary[Berth, float] = {}
	for berth: Berth in _berths:
		# Quem está saindo de uma parada ainda a ocupa, e alguém pode estar parado na frente dela.
		if berth.place != person.answer.place or not berth.held_by.is_empty() \
				or (not with_pairs and berth.stop.kind == FriendPlace.Kind.PAIR) or (only_clear
				and not (_steps.is_clear(berth.entry(), person.walker) and _steps.is_clear(berth.spot().origin, person.walker)
				and not _is_in_use(berth, person))):
			continue
		free.append(berth)
		# Um sorteio com pesos: a maior nota ganha, e quem pesa mais ganha mais vezes.
		wishes[berth] = pow(rng.randf(), 1.0 / TASTE[berth.stop.kind])
		if person.answer.kind == Kind.SEAT:
			wishes[berth] = (1000.0 if berth.stop.seat > 0.0 else 0.0) - berth.entry().distance_to(person.walker.spot)
	free.sort_custom(func(a: Berth, b: Berth) -> bool: return wishes[a] > wishes[b])
	return free


## Alguém ainda sai desta parada, ou passa por ela? A entrada é estreita: os dois se encontrariam
## de frente.
func _is_in_use(berth: Berth, person: Person) -> bool:
	return _people.values().any(func(other: Person) -> bool:
			return other != person and other.is_going() and FriendPlace._flat(other.walker.spot, berth.entry()) < DOORSTEP)


## Já está lá, sem caminho nem esmaecer.
func _place_now(person: Person) -> void:
	person.is_moving = false
	person.is_exiting = false
	person.is_late = false
	person.rest = rng.randf_range(FIRST_REST.x, FIRST_REST.y)
	person.waits_turn = false
	person.walker.is_paused = person.hold > 0.0
	if person.berth != null:
		person.home = person.berth.spot()
		_put(person, person.home, person.berth.place, person.berth.stop.seat, person.berth.entry())
	else:
		_put(person, person.home, _place_with(person.home.origin) if person.answer.kind == Kind.DOOR else null)


## Põe o corpo num ponto. Onde há caminho, já com as pernas de andar: trocar depois daria um tranco.
func _put(person: Person, spot: Transform3D, place: FriendPlace, seat: float = 0.0, entry: Vector3 = spot.origin) -> void:
	person.place = place
	_steps.put(person.walker, spot, seat, entry)
	if place != null or person.npc.is_strolling():
		_show_pose(person)
	else:
		person.npc.global_transform = spot


func _on_faded(shown: bool, person: Person) -> void:
	if shown:
		return
	if person.is_leaving:
		_remove(person)
	elif person.is_moving:
		_land(person)


## Quem não se vê aparece assim que o ponto dele estiver livre: ninguém surge em cima de você.
func _show_or_hide(person: Person) -> void:
	if person.is_moving or person.is_leaving or person.npc.get_alpha() > 0.0:
		return
	var clear := _steps.is_clear(person.walker.spot, person.walker, PASSING)
	if clear and not person.npc.is_shown():
		person.npc.fade_in()
		_steps.around.append(person.walker)  # quem ia surgir no mesmo ponto, agora, espera
		_steps.look_again()  # quem passa por perto já o vê
	elif not clear and person.npc.is_shown():
		person.npc.fade_out()  # o personagem ainda carregava, e alguém parou ali


# --- O tempo ------------------------------------------------------------------------------------

## Anda o tempo de todos (o _process chama; o teste também, para escolher a taxa de quadros).
func advance(delta: float) -> void:
	_catch_up = maxf(_catch_up - delta, 0.0)
	_look_around(delta)
	for person: Person in _people.values():
		_set_hold(person, maxf(person.hold - delta, 0.0))
		person.walker.is_paused = person.hold > 0.0 or person.waits_turn
		if not person.is_going() and not person.is_moving:
			person.rest -= delta
	_turns_in -= delta
	if _turns_in <= 0.0:
		_turns_in = TURNS_EVERY
		_give_turns()
	var going: Array[FriendSteps.Walker] = []
	var goers: Array[Person] = []
	var camera := get_viewport().get_camera_3d()
	for person: Person in _people.values():
		if person.is_going() and not person.is_moving and not person.is_leaving:
			person.walker.is_far = camera != null and _is_beyond(camera, person)
			goers.append(person)
			going.append(person.walker)
	_steps.advance(going, delta)
	for person: Person in goers:
		if person.walker.owed == 0.0:  # senão, ele não saiu do lugar neste quadro
			_follow(person)
	_update_pair(delta)
	_play_steps()


## Quem ocupa lugar agora: você, a equipe da luz, o cachorro e cada amigo que se vê.
func _look_around(delta: float) -> void:
	_steps.around.clear()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null:
		_you.velocity = (player.global_position - _you.spot) / delta if delta > 0.0 else Vector3.ZERO
		if _you.velocity.length() > 15.0:
			_you.velocity = Vector3.ZERO  # foi levado a outro lugar
		_you.spot = player.global_position
		_steps.around.append(_you)
	var crew_before := _crew
	_crew = {}
	for robot: CrewRobot in get_tree().get_nodes_in_group(CrewRobot.GROUP):
		if robot.buried >= 1.0:
			continue
		var someone: FriendSteps.Someone = crew_before.get(robot)
		if someone == null:
			someone = FriendSteps.Someone.new()
			someone.is_firm = true
			someone.spot = robot.global_position
		_crew[robot] = someone
		someone.velocity = (robot.global_position - someone.spot) / delta if delta > 0.0 else Vector3.ZERO
		someone.spot = robot.global_position
		_steps.around.append(someone)
	var dogs_before := _dogs
	_dogs = {}
	for dog: Dog in get_tree().get_nodes_in_group(Dog.GROUP):
		if not dog.visible:
			continue
		var someone: FriendSteps.Someone = dogs_before.get(dog)
		if someone == null:
			someone = FriendSteps.Someone.new()
		_dogs[dog] = someone
		someone.spot = dog.global_position
		someone.velocity = dog.get_velocity()
		_steps.around.append(someone)
	for person: Person in _people.values():
		if person.npc.get_alpha() > 0.0:
			if not person.is_going() or person.is_moving or person.is_leaving:
				person.walker.velocity = Vector3.ZERO
			_steps.around.append(person.walker)


## O corpo acompanha a conta, e quem chegou, ou não consegue chegar, muda de ideia.
func _follow(person: Person) -> void:
	var walker := person.walker
	if walker.stuck > LAST_RESORT:
		person.is_late = true  # surge já lá, e não outra vez no caminho que fechou
		_move(person)
		return
	if person.is_exiting and walker.act in [FriendSteps.Act.TURNING, FriendSteps.Act.STILL]:
		_show_pose(person)
		_move(person)
		return
	if walker.act == FriendSteps.Act.STILL and person.berth != null:
		var rests := RESTS[person.berth.stop.kind]
		person.rest = rng.randf_range(rests.x, rests.y)
	_show_pose(person)


func _show_pose(person: Person) -> void:
	var walker := person.walker
	person.npc.pose(walker.place(), walker.velocity, walker.seated, walker.seat,
			person.is_going() and (person.hold == 0.0 or walker.act != FriendSteps.Act.WALKING))


# --- A vez de andar --------------------------------------------------------------------------------

func _give_turns() -> void:
	var most: int = WALKING.get(AppConfig.get_quality(), WALKING["alta"])
	var walking: Array[Person] = []
	var waiting: Array[Person] = []
	var rested: Array[Person] = []
	for person: Person in _people.values():
		_show_or_hide(person)
		if person.is_moving or person.is_leaving:
			continue
		# Já na porta, a tabuleta diz o jogo; a caminho dela, ou na estante, quem diz é a plaquinha.
		var says_game := not (person.answer.kind == Kind.DOOR and person.is_home() and person.answer.door is GamePortal)
		if person.npc.show_game_name != says_game:
			person.npc.show_game_name = says_game
		if person.is_going():
			if person.walker.stuck > GIVE_UP and fmod(person.walker.stuck - GIVE_UP, TRY_AGAIN) < TURNS_EVERY * 1.5:
				_change_mind(person)
			if person.waits_turn:
				waiting.append(person)
			elif person.hold <= 0.0:
				walking.append(person)
		elif person.hold > 0.0 or person.npc.get_alpha() < 1.0:
			continue
		elif not person.is_home():
			# Surgiu no caminho da porta, ou acabou de ser solto: agora vai.
			if _walk_home(person):
				walking.append(person)
			else:
				_move(person)
		elif person.rest <= 0.0 and person.berth != null and not person in _pair and not (person.answer.kind == Kind.SEAT and person.berth.stop.seat > 0.0):
			rested.append(person)
	# Quem vai até uma porta passa na frente. Dos outros, se a qualidade baixou ou alguém abriu um jogo,
	# os que têm mais caminho pela frente esperam onde estão.
	var turn := func(person: Person) -> float: return person.walker.left() + (0.0 if person.answer.kind == Kind.DOOR else 10000.0)
	var goes_first := func(a: Person, b: Person) -> bool: return turn.call(a) < turn.call(b)
	walking.sort_custom(goes_first)
	waiting.sort_custom(goes_first)
	for person: Person in walking.slice(most):
		person.waits_turn = true
		person.walker.is_paused = true
	var room := most - walking.size()
	for person: Person in waiting:
		if room > 0:
			person.waits_turn = false
			person.walker.is_paused = person.hold > 0.0
			room -= 1
	# Quem descansou mais vai primeiro. Um por vez: cada rota custa quase 1 ms.
	rested = rested.filter(func(person: Person) -> bool:
			var place := person.berth.place
			var others := walking.filter(func(other: Person) -> bool: return other.place == place).size()
			return (others + 1) * STREET_EACH <= place.reach.y - place.reach.x)
	rested.sort_custom(func(a: Person, b: Person) -> bool: return a.rest < b.rest)
	if _invite(walking, room):
		return
	if room > 0 and not rested.is_empty():
		_set_out(rested[0])


# --- A dupla ---------------------------------------------------------------------------------------

## Passeia, sem jogar, sem estar ausente e sem sumir: pode conversar.
func _can_chat(person: Person) -> bool:
	return _people.get(person.steam_id) == person and not person.is_leaving and not person.is_moving \
			and person.answer.kind == Kind.STROLL and not person.npc.friend.is_playing()


## Chama dois para uma parada de dupla livre: os dois mais perto dela, e perto o bastante para
## chegar antes de a espera acabar.
func _invite(walking: Array[Person], room: int) -> bool:
	if _chat_in > 0.0 or not _pair.is_empty() or room < 2:
		return false
	var free: Array[Berth] = _berths.filter(func(berth: Berth) -> bool:
			return berth.stop.kind == FriendPlace.Kind.PAIR and berth.held_by.is_empty() \
					and _steps.is_clear(berth.entry()))
	var starts := free.filter(func(berth: Berth) -> bool:
			return berth.index == 0 and free.any(func(other: Berth) -> bool: return other.stop == berth.stop and other.index == 1))
	while not starts.is_empty():
		var first: Berth = starts.pop_at(rng.randi() % starts.size())
		var second: Berth = free.filter(func(other: Berth) -> bool: return other.stop == first.stop and other.index == 1)[0]
		var place := first.place
		var away := func(person: Person) -> float: return FriendPlace._flat(person.walker.spot, first.stop.place.origin)
		var near: Array = _people.values().filter(func(person: Person) -> bool:
				return _can_chat(person) and person.place == place and person.berth != null and person.berth.place == place \
						and not person.is_going() and person.hold <= 0.0 and person.npc.get_alpha() == 1.0 and away.call(person) < CHAT_WALK)
		var others := walking.filter(func(other: Person) -> bool: return other.place == place).size()
		if near.size() < 2 or (others + 2) * STREET_EACH > place.reach.y - place.reach.x:
			continue
		near.sort_custom(func(a: Person, b: Person) -> bool: return away.call(a) < away.call(b))
		var berths: Array[Berth] = [first, second]
		var routes: Array[FriendPlace.Route] = []
		for i: int in 2:
			var route := place.route(_steps.start_of(near[i].walker), berths[i].entry())
			if route == null or route.length > CHAT_WALK or not _steps.is_open(near[i].walker, route):
				break
			routes.append(route)
		if routes.size() < 2:
			continue
		for i: int in 2:
			var person: Person = near[i]
			_take(person, berths[i])
			_set_off(person, routes[i])
			_pair.append(person)
		_pair_stop = first.stop
		_chatting = false
		_chat_left = CHAT_WAIT
		return true
	_chat_in = TRY_AGAIN
	return false


## A conversa, ou a espera pelo outro. Quem deixou de poder, ou a parada, desfaz a dupla.
func _update_pair(delta: float) -> void:
	if _pair.is_empty():
		_chat_in -= delta
		return
	if not _pair.all(func(person: Person) -> bool:
			return _can_chat(person) and person.berth != null and person.berth.stop == _pair_stop):
		_end_pair()
		return
	_chat_left -= delta
	if not _chatting:
		if _pair.all(func(person: Person) -> bool: return person.is_home()):
			_chatting = true
			_chat_left = rng.randf_range(CHAT_FOR.x, CHAT_FOR.y)
			_talker = rng.randi() % 2
			_swap_in = 0.0
		elif _chat_left <= 0.0:
			_end_pair()
		return
	if _chat_left <= 0.0:
		_end_pair()
		return
	# Acena o que está mais longe de você (o outro fica no meio: este é quem olha para o seu lado).
	# Escolhido só enquanto você não chegou, para nunca acenarem os dois.
	var away := _pair.map(func(person: Person) -> float: return FriendPlace._flat(person.walker.spot, _you.spot))
	if away.min() > FriendNpc.LOOK_ON:
		for i: int in 2:
			_pair[i].npc.greets_in_chat = away[i] >= away[1 - i] and (i == 0 or away[1] > away[0])
	_swap_in -= delta
	if _swap_in <= 0.0:
		_swap_in = rng.randf_range(CHAT_TURN.x, CHAT_TURN.y)
		_talker = 1 - _talker
		for i: int in 2:
			_pair[i].npc.chat(AvatarClips.TALK if i == _talker else AvatarClips.IDLE_LISTENING)


## Acabou: cada um segue o passeio daqui a pouco.
func _end_pair() -> void:
	for person: Person in _pair:
		if is_instance_valid(person.npc):
			person.npc.chat(&"")
			person.rest = rng.randf_range(0.5, 3.0)
	_pair.clear()
	_chatting = false
	_chat_in = rng.randf_range(CHAT_AFTER.x, CHAT_AFTER.y)


# --- Os passos -------------------------------------------------------------------------------------

## Só os que andam mais perto da câmera soam. O passo dos outros é perdido, e não guardado.
func _play_steps() -> void:
	var camera := get_viewport().get_camera_3d()
	var near: Array[Person] = []
	var stepped: Array[Person] = []
	for person: Person in _people.values():
		if person.npc.take_step():
			stepped.append(person)
		if camera != null and person.is_going() and person.npc.get_alpha() > 0.0 \
				and camera.global_position.distance_to(person.walker.spot) < STEP_HEAR:
			near.append(person)
	if stepped.is_empty() or near.is_empty():
		return
	var ears := camera.global_position
	near.sort_custom(func(a: Person, b: Person) -> bool:
			return ears.distance_squared_to(a.walker.spot) < ears.distance_squared_to(b.walker.spot))
	for person: Person in near.slice(0, STEP_VOICES):
		if person not in stepped:
			continue
		var voice := _voices[_next_voice]
		_next_voice = (_next_voice + 1) % STEP_VOICES
		voice.global_position = person.walker.spot
		var sounds: Array = Player.FOOTSTEP_SURFACES[_surface_at(person)]
		voice.stream = sounds.pick_random()
		voice.pitch_scale = randf_range(0.9, 1.1)
		voice.play()
		steps_played += 1


## Do que é o chão debaixo dele, pelo critério do Player: a marca "footstep" do corpo de colisão.
func _surface_at(person: Person) -> String:
	var at := person.walker.spot
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.6, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Node = hit.get("collider")
	var surface := str(collider.get_meta("footstep", "")) if collider != null else ""
	return surface if Player.FOOTSTEP_SURFACES.has(surface) else Player.DEFAULT_SURFACE


## Sai para outra parada. Sem caminho livre, fica mais um pouco.
func _set_out(person: Person) -> void:
	if not _choose_way(person):
		person.rest = TRY_AGAIN


## O caminho fechou: outra parada, ou de volta ao banco de que se levantava. Quem vai a uma porta
## pergunta de novo onde fica nela: alguém pode ter parado no ponto dele.
func _change_mind(person: Person) -> void:
	if person.berth == null:
		if person.walker.act == FriendSteps.Act.WALKING:
			_find_home(person)
			if not _walk_home(person):
				_move(person)
	elif person.walker.act == FriendSteps.Act.RISING:
		_steps.sit_back(person.walker)
		_retake(person)
	elif person.walker.act != FriendSteps.Act.TURNING:
		_choose_way(person)


## Ao desistir de se levantar, a parada de antes volta a ser dele (ninguém a tomou: ele está nela).
func _retake(person: Person) -> void:
	for berth: Berth in _berths:
		if berth.spot().origin.distance_to(person.walker.goal().origin) < 0.01:
			_take(person, berth)
			return


## Escolhe a parada e o caminho até ela. false = nenhuma serve agora.
func _choose_way(person: Person) -> bool:
	if person.answer.place != person.place:
		return false
	var from := _steps.start_of(person.walker)
	var seeks_bench := person.answer.kind == Kind.SEAT
	var tries := 0
	for berth: Berth in _free_berths(person, true, false):
		if tries == CHOICES or (seeks_bench and berth.stop.seat == 0.0 and person.berth != null):
			break  # o ausente que já tem uma parada só a troca por um banco
		var away := FriendPlace._flat(from, berth.entry())
		if not seeks_bench and not berth.place.is_loop and (away < STROLL.x or away > STROLL.y):
			continue
		tries += 1
		if _start(person, berth, from):
			return true
	# Num lugar que dá a volta, cheio, passear é dar a volta e parar no mesmo ponto; e, se o caminho
	# fechou, é chegar lá pelo outro lado.
	return person.berth != null and person.berth.place.is_loop and not seeks_bench and _start(person, person.berth, from)


func _start(person: Person, berth: Berth, from: Vector3) -> bool:
	var way := person.way
	if berth.place.is_loop:
		way = -way if person.is_going() else (1.0 if rng.randf() < 0.5 else -1.0)
	var route := _round_route(berth.place, from, berth.entry(), way, not person.is_going()) if berth.place.is_loop \
			else berth.place.route(from, berth.entry())
	if route == null or not _steps.is_open(person.walker, route):
		return false
	_take(person, berth)
	person.way = way
	_set_off(person, route)
	return true


## A rota que dá a volta por este lado (1 = no sentido do caminho). "strolls" = a passeio: se a
## parada fica logo ali, dá uma volta inteira antes. O lugar só sabe ir pelo lado mais curto:
## aqui ela é feita de pedaços menores que meia volta, emendados no meio da rua.
static func _round_route(place: FriendPlace, from: Vector3, to: Vector3, way: float, strolls: bool) -> FriendPlace.Route:
	var around := place.reach.y - place.reach.x
	var start := place.path.get_closest_offset(Vector3(from.x, 0.0, from.z))
	var share := fposmod((place.path.get_closest_offset(Vector3(to.x, 0.0, to.z)) - start) * way / around, 1.0)
	if strolls and share < LAP:
		share += 1.0
	var legs := ceili(share / LAP)
	var points := PackedVector3Array()
	var rooms := PackedFloat32Array()
	var at := from
	for i: int in legs:
		var next := to
		if i < legs - 1:
			next = place.path.sample_baked(place.reach.x + fposmod(start + way * around * share * (i + 1) / legs - place.reach.x, around))
			next.y = place.ground
		var leg := place.route(at, next)
		if leg == null:
			return null
		for k: int in range(0 if i == 0 else 1, leg.points.size()):
			points.append(leg.points[k])
			# Na emenda a rua continua inteira: só as pontas de verdade se estreitam.
			var is_seam := (i > 0 and FriendPlace._flat(leg.points[k], at) < place.half_width) \
					or (i < legs - 1 and FriendPlace._flat(leg.points[k], next) < place.half_width)
			rooms.append(place.half_width if is_seam else leg.rooms[k])
		at = next
	return FriendPlace.Route.new(points, rooms) if points.size() > 1 else null
