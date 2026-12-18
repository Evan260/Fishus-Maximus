class_name RedeemBox
extends VBoxContainer
## The website build's Redeem a code, opened from Settings: the code a creator gave away, and Redeem. What the server
## says against it shows as a toast, and the window closes once the full game is open.

const WIDTH := 300.0
const CODE_LENGTH := 12

var _code: LineEdit
var _redeem: Button
var _asking := false


static func open() -> RedeemBox:
	var list := Ui.window("Redeem a code", WIDTH, 100)
	var box := RedeemBox.new()
	box.add_theme_constant_override("separation", 4)
	list.add_child(box)
	box._build()
	return box


func _build() -> void:
	var intro := Ui.label(self, "Type the code you were given to unlock the full game.", "MutedLabel")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	_code = LineEdit.new()
	_code.name = "RedeemCode"
	_code.placeholder_text = "XXXX-XXXX-XXXX"
	_code.max_length = 20
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_code)
	_redeem = Ui.button(row, "Redeem", _try)
	_code.text_changed.connect(func(_t: String) -> void: _refresh())
	_code.text_submitted.connect(func(_t: String) -> void: _try())
	FullGame.finished.connect(_on_finished)
	_refresh()
	_code.grab_focus.call_deferred()


## Twelve letters and digits once the dashes and spaces are gone; which ones make a real code is the server's to say.
func _code_ok() -> bool:
	var code := FullGame.normalize(_code.text)
	for c in code:
		if not ((c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
			return false
	return code.length() == CODE_LENGTH


func _refresh() -> void:
	_redeem.disabled = _asking or not _code_ok()


func _try() -> void:
	if _asking or not _code_ok():
		return
	_asking = true
	_refresh()
	FullGame.redeem_code(_code.text)


func _on_finished(result: String) -> void:
	if result == "redeemed":
		Ui.close_window()
		return
	_asking = false
	_refresh()
