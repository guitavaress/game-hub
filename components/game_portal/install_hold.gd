class_name InstallHold
extends RefCounted
## SEGURAR E PARA INSTALAR (Fase 26.6; fora do portal desde a 26.10): a regra que a
## porta apagada e a capa apagada da estante usam. Ela mostra o círculo, decide se a
## segurada vale e pede a instalação à Steam.
##
## Quem usa responde ao "segurar E" do jogador (o contrato está no
## Player._update_interact) e repassa:
##   get_hold_seconds → SECONDS;  set_hold → hold();  interact → ask()
## e chama cancel() se sumir no meio.

## Segundos segurando E até pedir a instalação.
const SECONDS: float = 1.2

## A janela do hub está na frente? Só os testes trocam.
var focus_checker: Callable = func() -> bool: return DisplayServer.window_is_focused()

## A SEGURADA do E: o círculo está na tela por causa dela; ele encheu; ou a segurada
## não vale (só soltar e segurar de novo resolve).
var _shown: bool = false
var _filled: bool = false
var _refused: bool = false


## O E está sendo segurado (0 = acabou: soltou, desviou o olhar ou encheu). Se num
## momento dela não dava para pedir, a segurada inteira não vale: quem volta da janela
## da Steam com o botão ainda apertado não pede nada sem querer.
func hold(ratio: float, app_id: int, game_name: String) -> void:
	if ratio <= 0.0:
		_refused = false
	else:
		_refused = _refused or not _can_ask(app_id)
		if _refused:
			ratio = 0.0
		_filled = ratio >= 1.0
	if ratio <= 0.0 and not _shown:
		return
	_shown = ratio > 0.0
	ScreenFade.set_door_charge(ratio, game_name,
			GameCategories.get_neon_color(GameCategories.get_category_id(app_id)),
			InputDevice.fill("solte {interact} para cancelar"), true)


## A segurada encheu. Se a pessoa fechou a janela da Steam sem confirmar, segurar de
## novo a abre outra vez.
func ask(app_id: int, game_name: String, player: Player) -> void:
	if not _filled:
		return  # a segurada não valia
	_filled = false
	if InstallWatch.request(app_id):
		return
	player.get_hud().show_report("Não consegui pedir a instalação de %s\n" % game_name
			+ "Abra a Steam e tente de novo.", Toast.Kind.ERROR)


## Quem estava sendo segurado sumiu: o círculo não fica preso na tela.
func cancel() -> void:
	_refused = false
	if _shown:
		_shown = false
		ScreenFade.set_door_charge(0.0)


## Dá para pedir agora? Com a janela da Steam na frente, não: o controle continua
## chegando ao hub, e o botão apertado lá pediria de novo aqui.
func _can_ask(app_id: int) -> bool:
	return app_id > 0 and GamePortal.state_of(app_id) == GamePortal.State.NOT_INSTALLED \
			and focus_checker.call()
