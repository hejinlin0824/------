extends CanvasLayer

## 对话框 UI 脚本
## 管理对话显示、输入、发送

# --- 节点引用 ---
@onready var npc_name_label: Label = $Panel/MarginContainer/VBox/NPCName
@onready var affection_label: Label = $Panel/MarginContainer/VBox/Affection
@onready var chat_log: VBoxContainer = $Panel/MarginContainer/VBox/ScrollContainer/ChatLog
@onready var scroll: ScrollContainer = $Panel/MarginContainer/VBox/ScrollContainer
@onready var input_line: LineEdit = $Panel/MarginContainer/VBox/HBox/Input
@onready var send_btn: Button = $Panel/MarginContainer/VBox/HBox/SendBtn
@onready var end_btn: Button = $Panel/MarginContainer/VBox/HBox/EndBtn
@onready var loading_label: Label = $Panel/MarginContainer/VBox/LoadingLabel

# --- 状态 ---
var _current_npc_id: String = ""
var _current_npc_name: String = ""
var _current_personality: String = ""
var _is_sending: bool = false

# --- 信号 ---
signal dialogue_ended


func _ready() -> void:
	# 默认隐藏
	visible = false
	# 连接按钮信号
	send_btn.pressed.connect(_on_send)
	end_btn.pressed.connect(_on_end)
	input_line.text_submitted.connect(_on_text_submitted)
	# 连接 AI 管理器信号
	NpcAi.response_received.connect(_on_response_received)
	NpcAi.error_occurred.connect(_on_error)


## 打开对话框
func open_dialogue(npc_id: String, npc_name: String, personality: String) -> void:
	_current_npc_id = npc_id
	_current_npc_name = npc_name
	_current_personality = personality
	_is_sending = false

	# 清空聊天记录
	for child in chat_log.get_children():
		child.queue_free()

	# 更新标题和好感度
	npc_name_label.text = npc_name
	_update_affection()

	# 显示并聚焦输入框
	visible = true
	input_line.text = ""
	loading_label.visible = false
	input_line.grab_focus()


## 关闭对话框
func close_dialogue() -> void:
	visible = false
	_current_npc_id = ""
	_is_sending = false
	dialogue_ended.emit()


#region 内部逻辑

## 发送消息
func _send_message() -> void:
	var text: String = input_line.text.strip_edges()
	if text == "" or _is_sending:
		return

	_is_sending = true
	input_line.text = ""
	input_line.editable = false
	send_btn.disabled = true
	loading_label.visible = true

	# 显示玩家消息气泡
	_add_message_bubble("你: " + text, Color("#4a90d9"))

	# 调用 AI
	NpcAi.send_message(_current_npc_id, _current_npc_name, _current_personality, text)


## 添加消息气泡到聊天记录
func _add_message_bubble(text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 20)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chat_log.add_child(label)
	# 滚动到底部
	await get_tree().process_frame
	scroll.scroll_vertical = scroll.scroll_vertical + 99999


## 更新好感度显示
func _update_affection() -> void:
	var aff: int = NpcAi.get_affection(_current_npc_id)
	affection_label.text = "好感度: " + str(aff) + "/100"


## 清理 AI 回复中的标记标签后显示
func _clean_response(raw: String) -> String:
	var cleaned: String = raw
	# 移除 [记忆:xxx]
	var mem_re: RegEx = RegEx.new()
	mem_re.compile("\\[记忆:\\s*.+?\\]")
	cleaned = mem_re.sub(cleaned, "")
	# 移除 [好感+N/-N]
	var aff_re: RegEx = RegEx.new()
	aff_re.compile("\\[好感[+-]\\d+\\]")
	cleaned = aff_re.sub(cleaned, "")
	return cleaned.strip_edges()

#endregion


#region 信号回调

func _on_send() -> void:
	_send_message()


func _on_text_submitted(text: String) -> void:
	_send_message()


func _on_end() -> void:
	close_dialogue()


func _on_response_received(npc_id: String, text: String) -> void:
	if npc_id != _current_npc_id:
		return

	_is_sending = false
	input_line.editable = true
	send_btn.disabled = false
	loading_label.visible = false

	# 显示 NPC 回复（清理标记后）
	var clean: String = _clean_response(text)
	_add_message_bubble(_current_npc_name + ": " + clean, Color("#e8c547"))
	_update_affection()

	# 重新聚焦输入框
	input_line.grab_focus()


func _on_error(npc_id: String, error_msg: String) -> void:
	if npc_id != _current_npc_id:
		return

	_is_sending = false
	input_line.editable = true
	send_btn.disabled = false
	loading_label.visible = false

	_add_message_bubble("【错误】" + error_msg, Color("#ff4444"))
	input_line.grab_focus()

#endregion
