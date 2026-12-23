class_name PlayerMotion
extends RefCounted
## O PESO do jogador (Fase 24.7): a que velocidade ele anda e em quanto tempo chega lá
## e para. São só contas, sem nó e sem estado: o Player guarda os números e chama a cada
## passo da física. O corpo (AvatarBody) só mostra: a inclinação sai desta velocidade.

## A velocidade cheia (m/s): em casa e na rua, andando e com Shift.
const HOME_WALK: float = 1.8
const HOME_SPRINT: float = 3.5
const STREET_WALK: float = 3.5
const STREET_SPRINT: float = 6.5
## De ré, vale este tanto dela.
const BACK_SHARE: float = 0.6
## O peso médio (a escolha do dono na 24.4): o tempo (s) de parado até a velocidade
## cheia, e dela até parar. Vale para qualquer velocidade.
const START_SECONDS: float = 0.30
const STOP_SECONDS: float = 0.25
## No ar o controle é menor: a velocidade muda neste tanto do que mudaria no chão.
const AIR_CONTROL: float = 0.35


## A velocidade cheia agora. "street" vai de 0 (em casa) a 1 (na rua): no meio, a
## passagem pela porta.
static func full_speed(street: float, sprint: bool, back: bool) -> float:
	var speed := lerpf(HOME_SPRINT, STREET_SPRINT, street) if sprint else lerpf(HOME_WALK, STREET_WALK, street)
	return speed * BACK_SHARE if back else speed


## A maior velocidade desta manobra, que o advance() usa: a pedida ou, freando, a que
## se tinha ao começar a frear (por isso o "before", o valor do passo anterior).
static func peak(before: float, velocity: Vector2, wanted: Vector2) -> float:
	if wanted.length() >= velocity.length():
		return wanted.length()
	return maxf(before, velocity.length())


## A velocidade nova, no plano do chão. A mudança é constante durante a manobra: o tempo
## até a velocidade cheia e até parar é o mesmo com qualquer "delta".
static func advance(velocity: Vector2, wanted: Vector2, fastest: float, on_floor: bool, delta: float) -> Vector2:
	var braking := wanted.length() < velocity.length() or velocity.dot(wanted) < 0.0
	var change := fastest / (STOP_SECONDS if braking else START_SECONDS)
	return velocity.move_toward(wanted, change * (1.0 if on_floor else AIR_CONTROL) * delta)
