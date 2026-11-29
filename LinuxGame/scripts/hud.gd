extends CanvasLayer

signal solo_requested
signal host_requested(port: int)
signal join_requested(address: String, port: int)
signal leave_requested

const NAVY := Color("#102732")
const MINT := Color("#9ceadb")
const WHITE := Color("#f1f6f1")
const GOLD := Color("#ffce8e")
var menu: Control
var game: Control
var objective: Label
var clock: Label
var detail: Label
var action: Label
var modal: PanelContainer
var modal_title: Label
var modal_text: Label
var notice: Label
var address: LineEdit
var port_field: SpinBox
var heading: Label
var crosshair: Label
var danger: ColorRect

func _ready() -> void:
	menu = _surface()
	game = _surface()
	_build_menu()
	_build_game()
	show_menu("")

func show_menu(message: String) -> void:
	menu.show()
	game.hide()
	notice.text = message

func show_game() -> void:
	menu.hide()
	game.show()

func set_notice(message: String) -> void:
	notice.text = message

func set_hud(title: String, instructions: String, timer: String, hint: String, warning: bool) -> void:
	heading.text = title
	objective.text = instructions
	clock.text = timer
	clock.modulate = GOLD if warning else MINT
	action.text = hint

func set_modal(title: String, text: String, controls: String) -> void:
	modal.visible = not title.is_empty()
	modal_title.text = title
	modal_text.text = text
	detail.text = controls
	crosshair.visible = not modal.visible

func set_water_warning(intensity: float) -> void:
	danger.color.a = clampf(intensity, 0.0, 0.22)

func _surface() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	return root

func _build_menu() -> void:
	var veil := ColorRect.new()
	veil.color = Color(0.032,0.094,0.13,0.93)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var card := _panel(620)
	center.add_child(card)
	var rows := _rows(card)
	rows.add_child(_label("VOYAGE INTERRUPTED", 43, WHITE))
	rows.add_child(_label("РЕЙС ПРЕРВАН", 19, MINT))
	var summary := _label("Нижние палубы затапливает. Соберите экипаж у шлюпки и покиньте лайнер.",21,WHITE)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(summary)
	var solo := _button(rows,"Одиночный рейс")
	solo.pressed.connect(func() -> void: solo_requested.emit())
	var ports := HBoxContainer.new()
	rows.add_child(ports)
	ports.add_child(_label("Порт UDP", 17, WHITE))
	port_field = SpinBox.new()
	port_field.min_value = 1024
	port_field.max_value = 65535
	port_field.value = 27190
	port_field.custom_minimum_size.x = 106
	ports.add_child(port_field)
	var host := _button(ports,"Создать комнату")
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.pressed.connect(func() -> void: host_requested.emit(int(port_field.value)))
	var join_row := HBoxContainer.new()
	rows.add_child(join_row)
	address = LineEdit.new()
	address.placeholder_text = "IP-адрес или имя хоста"
	address.custom_minimum_size.y = 42
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(address)
	var join := _button(join_row, "Подключиться")
	join.pressed.connect(_emit_join)
	address.text_submitted.connect(func(_text: String) -> void: _emit_join())
	var note := _label("До 4 игроков · локальная сеть или прямое подключение через интернет", 15, Color("#bfd0d5"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(note)
	notice = _label("", 16, GOLD)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(notice)

func _build_game() -> void:
	danger = ColorRect.new()
	danger.color = Color(0.02,0.43,0.62,0)
	danger.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(danger)

	var strip := _panel(520, 12)
	strip.position = Vector2(20,20)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(strip)
	var rows := _rows(strip)
	heading = _label("", 17, MINT)
	rows.add_child(heading)
	objective = _label("",19,WHITE)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(objective)
	clock = _label("", 20, GOLD)
	rows.add_child(clock)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(center)
	modal = _panel(505)
	center.add_child(modal)
	var modal_rows := _rows(modal)
	modal_title = _label("",32,WHITE)
	modal_rows.add_child(modal_title)
	modal_text = _label("",20,WHITE)
	modal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_rows.add_child(modal_text)
	detail = _label("",17,MINT)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_rows.add_child(detail)
	var leave := _button(modal_rows,"Вернуться в меню")
	leave.pressed.connect(func() -> void: leave_requested.emit())

	var reticle := CenterContainer.new()
	reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(reticle)
	crosshair = _label("+",19,Color("#dcf7ef"))
	reticle.add_child(crosshair)
	var bottom := CenterContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -65
	bottom.offset_bottom = -12
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(bottom)
	action = _label("",18,WHITE)
	action.add_theme_color_override("font_outline_color",Color("#0c191f"))
	action.add_theme_constant_override("outline_size",8)
	bottom.add_child(action)

func _emit_join() -> void:
	var target := address.text.strip_edges()
	if target.is_empty():
		set_notice("Введите IP-адрес или имя компьютера друга.")
		return
	join_requested.emit(target,int(port_field.value))

func _label(text: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _panel(width: int, padding: int = 24) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	var style := StyleBoxFlat.new()
	style.bg_color = Color(NAVY,0.96)
	style.border_color = Color("#3f6f76")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	panel.add_theme_stylebox_override("panel",style)
	return panel

func _rows(parent: Control) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",10)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rows)
	return rows

func _button(parent: Control, title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size",18)
	for name in ["normal","hover","pressed"]:
		var state := StyleBoxFlat.new()
		state.bg_color = Color("#244951") if name == "normal" else Color("#376572")
		state.set_corner_radius_all(7)
		state.content_margin_left = 12
		state.content_margin_right = 12
		button.add_theme_stylebox_override(name,state)
	parent.add_child(button)
	return button
