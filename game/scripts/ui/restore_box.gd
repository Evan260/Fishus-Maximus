class_name RestoreBox
extends VBoxContainer
## The website build's Restore purchase, opened from Settings: the email address the full game was bought with, Send
## code, the code the server emails to it, and Unlock. What goes wrong shows as a toast, and the window closes once the
## full game is open.

const WIDTH := 300.0
const CODE_LENGTH := 6

var _email: LineEdit
var _code: LineEdit
var _send: Button
var _unlock: Button
var _sent: Label
var _asking := false


static func open() -> RestoreBox:
	var list := Ui.window("Restore purchase", WIDTH, 150)
	var box := RestoreBox.new()
	box.add_theme_constant_override("separation", 4)
	list.add_child(box)
	box._build()
	return box


func _build() -> void:
	var intro := Ui.label(self, "Type the email address you bought the full game with, and we will send a code to it.", "MutedLabel")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	_email = _field(row, "RestoreEmail", "Email address", 254)
	_send = Ui.button(row, "Send code", _send_code)
	_sent = Ui.label(self, "If that address bought the full game, a code is on its way to it. It works for 15 minutes.", "MutedLabel")
	_sent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sent.visible = false
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 4)
	add_child(code_row)
	_code = _field(code_row, "RestoreCode", "6-digit code", CODE_LENGTH)
	_unlock = Ui.button(code_row, "Unlock", _restore)
	_email.text_changed.connect(func(_t: String) -> void: _refresh())
	_code.text_changed.connect(func(_t: String) -> void: _refresh())
	_email.text_submitted.connect(func(_t: String) -> void: _send_code())
	_code.text_submitted.connect(func(_t: String) -> void: _restore())
	FullGame.finished.connect(_on_finished)
	_refresh()
	_email.grab_focus.call_deferred()


func _field(parent: Node, id: String, hint: String, longest: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = id
	field.placeholder_text = hint
	field.max_length = longest
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field


func _email_ok() -> bool:
	var email := _email.text.strip_edges()
	var at := email.find("@")
	return at > 0 and email.find(".", at) > at + 1 and not email.ends_with(".") and not email.contains(" ")


func _code_ok() -> bool:
	var code := _code.text.strip_edges()
	return code.length() == CODE_LENGTH and code.is_valid_int()


func _refresh() -> void:
	_send.disabled = _asking or not _email_ok()
	_unlock.disabled = _asking or not _email_ok() or not _code_ok()


func _send_code() -> void:
	if _asking or not _email_ok():
		return
	_asking = true
	_refresh()
	FullGame.send_code(_email.text)


func _restore() -> void:
	if _asking or not _email_ok() or not _code_ok():
		return
	_asking = true
	_refresh()
	FullGame.restore_with_code(_email.text, _code.text)


func _on_finished(result: String) -> void:
	_asking = false
	if result == "restored":
		Ui.close_window()
		return
	if result == "code_sent":
		_sent.visible = true
		_code.grab_focus()
	_refresh()
