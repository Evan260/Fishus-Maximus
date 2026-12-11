extends "res://tests/test_case.gd"
## The two moments the game asks Google Play for a rating, through PhoneReview: the first order filled and the end of a
## client's whole story, each asked once, never beside old Rufus's lessons or the free game's end card.

const PATH := "user://test_review_moments.cfg"


## Stands in for the phone's plugin, counting the times it is asked.
class FakePhone:
	extends RefCounted
	var asked := 0

	func ask_for_review() -> void:
		asked += 1


var _phone: Object
var _path := ""


func _start() -> FakePhone:
	_phone = PhoneReview.phone
	_path = PhoneReview.path
	PhoneReview.path = PATH
	DirAccess.remove_absolute(PATH)
	var fake := FakePhone.new()
	PhoneReview.phone = fake
	Game.new_game("Test", "mutt")
	Game.state["guide"]["finished"] = true
	return fake


func _finish() -> void:
	PhoneReview.phone = _phone
	PhoneReview.path = _path
	DirAccess.remove_absolute(PATH)


## Fills the client's next request, as giving them the fish does, then tells the moments.
func _fill(client: String) -> bool:
	Story.advance_client(Game.state, client)
	return ReviewMoments.order_filled(Game.state, client)


func test_the_first_order_asks_once() -> void:
	var fake := _start()
	check(fake.asked == 0, "nothing is asked before an order is filled")
	check(_fill("cook"), "the first order filled asks")
	check(fake.asked == 1, "the phone is asked once: %d" % fake.asked)
	check(not _fill("cook"), "the next order does not ask again")
	check(not _fill("trimalchio"), "nor another client's first order")
	check(fake.asked == 1, "still asked once: %d" % fake.asked)
	_finish()


func test_a_whole_story_asks_once() -> void:
	var fake := _start()
	_fill("cook")
	check(fake.asked == 1, "the first order asked")
	var steps: int = Data.clients["cook"]["steps"].size()
	for i in steps - 2:
		_fill("cook")
	check(fake.asked == 1, "the orders between ask nothing: %d" % fake.asked)
	check(_fill("cook"), "the last order of the story asks")
	check(fake.asked == 2, "the story's end is a second ask: %d" % fake.asked)
	for i in Data.clients["trimalchio"]["steps"].size():
		_fill("trimalchio")
	check(fake.asked == 2, "a second story ending does not ask again: %d" % fake.asked)
	_finish()


func test_a_lesson_or_the_end_card_holds_the_ask_back() -> void:
	var fake := _start()
	var was: bool = Settings.guide
	Settings.guide = true
	Game.state["guide"] = {"done": [], "finished": false}
	check(not _fill("cook"), "no ask while old Rufus has a lesson to give")
	Game.state["guide"]["finished"] = true
	Game.acts_as_demo = true
	Game.state["demo_done"] = true
	check(not _fill("cook"), "no ask while the free game's end card is due")
	Game.state["demo_card_seen"] = true
	check(_fill("cook"), "the next order asks once both are done with")
	check(fake.asked == 1, "asked once in all: %d" % fake.asked)
	Game.acts_as_demo = false
	Settings.guide = was
	_finish()


func test_a_computer_asks_nothing() -> void:
	var fake := _start()
	PhoneReview.phone = null
	check(not PhoneReview.ask("first_order"), "ask is false with no phone")
	check(not _fill("cook"), "an order filled asks nothing on a computer")
	check(fake.asked == 0, "the fake was never asked")
	_finish()
