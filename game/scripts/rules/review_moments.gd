class_name ReviewMoments
## The two happy moments at which the game asks Google Play for a rating, through PhoneReview: the first order a
## client's request is filled, and the end of a client's whole story. Both are in the town with the order's window
## closed. A moment that falls while old Rufus is speaking or the free game's end card is due is let go, and the
## next order is the next chance, since PhoneReview only remembers the moments it really asked at.

const FIRST_ORDER := "first_order"
const STORY_DONE := "story_done"


## Called once a client has been given what they asked for; says whether Play was asked.
static func order_filled(state: Dictionary, client: String) -> bool:
	if _busy(state):
		return false
	if Story.client_step(state, client).is_empty():
		return PhoneReview.ask(STORY_DONE)
	return PhoneReview.ask(FIRST_ORDER)


## Whether something else already holds the player's attention: one of Rufus's lessons, or the end of the free game.
static func _busy(state: Dictionary) -> bool:
	if Settings.guide and (not Guide.step(state).is_empty() or Guide.farewell_due(state)):
		return true
	return Game.is_demo() and state.get("demo_done", false) and not state.get("demo_card_seen", false)
