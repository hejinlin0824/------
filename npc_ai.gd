extends Node

## NPC AI 管理器（自动加载单例）
## 负责 DeepSeek API 调用、记忆文件读写、好感度管理

# --- DeepSeek API 配置 ---
const API_URL := "https://api.deepseek.com/chat/completions"
const API_KEY := "sk-e1a059c5a2e2471ab11ee30f2d0a19f1"
const MODEL := "deepseek-chat"

# --- 记忆文件目录 ---
const MEMORY_DIR := "user://npc_memory/"

# --- 信号 ---
signal response_received(npc_id: String, text: String)
signal error_occurred(npc_id: String, error_msg: String)

# --- NPC 数据缓存 ---
var _npc_data: Dictionary = {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(MEMORY_DIR)


#region 公开接口

## 发送聊天消息
func send_message(npc_id: String, npc_name: String, personality: String, user_message: String) -> void:
	_init_npc_data(npc_id)
	var data: Dictionary = _npc_data[npc_id]
	data.chat_history.append({"role": "user", "content": user_message})

	var system_prompt: String = _build_system_prompt(npc_name, personality, data.memory, data.affection)
	var messages: Array = [{"role": "system", "content": system_prompt}]
	messages.append_array(data.chat_history.slice(-20))

	var body: String = JSON.stringify({
		"model": MODEL,
		"messages": messages,
		"temperature": 0.8,
		"max_tokens": 300,
	})

	var headers: PackedStringArray = [
		"Content-Type: application/json",
		"Authorization: Bearer " + API_KEY,
	]

	var http: HTTPRequest = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_request_completed.bind(npc_id, http), CONNECT_ONE_SHOT)
	var err: int = http.request(API_URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		error_occurred.emit(npc_id, "网络请求失败: " + str(err))
		http.queue_free()


## 获取好感度
func get_affection(npc_id: String) -> int:
	_init_npc_data(npc_id)
	return _npc_data[npc_id].affection


## 生成状态描述（基于性格，不消耗 API）
func get_status_description(npc_id: String, npc_name: String, personality: String, state: String) -> String:
	match state:
		"idle":
			if "码农" in personality:
				return npc_name + "在原地发呆，似乎在想什么代码问题"
			elif "话少" in personality:
				return npc_name + "安静地站在那里"
			else:
				return npc_name + "在原地休息"
		"walking":
			if "码农" in personality:
				return npc_name + "在附近走走，活动一下僵硬的身体"
			elif "话少" in personality:
				return npc_name + "默默地在附近散步"
			else:
				return npc_name + "正在四处闲逛"
		"talking":
			return npc_name + "正在和你说话"
		_:
			return npc_name + "在发呆"

#endregion


#region 内部逻辑

func _build_system_prompt(npc_name: String, personality: String, memory: Array, affection: int) -> String:
	var p: String = "你是" + npc_name + "，" + personality + "。\n\n"
	p += "你生活在一个像素风格的2D世界里，现在有人走过来和你说话。\n"
	p += "你要完全沉浸在这个角色中，用符合你性格的方式说话。\n\n"

	p += "【好感度】: " + str(affection) + "/100"
	if affection >= 80:
		p += "（非常亲密的朋友）"
	elif affection >= 60:
		p += "（关系不错的朋友）"
	elif affection >= 40:
		p += "（普通熟人）"
	elif affection >= 20:
		p += "（不太熟的点头之交）"
	else:
		p += "（陌生人）"
	p += "\n\n"

	p += "【你的记忆】:\n"
	if memory.is_empty():
		p += "（还没有任何记忆）\n"
	else:
		for m in memory:
			p += "- " + str(m) + "\n"
	p += "\n"

	p += "【重要规则】:\n"
	p += "1. 保持角色性格，不要打破第四面墙\n"
	p += "2. 话少就真的话少，简短回复，不要啰嗦\n"
	p += "3. 如果对话中有值得记住的事情，在回复末尾用 [记忆:xxx] 标记\n"
	p += "4. 如果对方让你不高兴了用 [好感-N] 标记，让你开心了用 [好感+N] 标记（N为1-10的数字）\n"
	p += "5. 记忆标记示例: [记忆:今天有个路人跟我打招呼了]\n"
	p += "6. 一次回复最多添加1条记忆和1个好感变化\n"
	p += "7. 绝对不要在对话正文中暴露这些标记语法\n"

	return p


func _on_request_completed(
	result: int, code: int, _headers: PackedStringArray, body: PackedByteArray,
	npc_id: String, http: HTTPRequest
) -> void:
	http.queue_free()

	if result != HTTPRequest.RESULT_SUCCESS:
		error_occurred.emit(npc_id, "请求失败，结果码: " + str(result))
		return

	if code != 200:
		error_occurred.emit(npc_id, "API 错误 " + str(code) + ": " + body.get_string_from_utf8())
		return

	var json: JSON = JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		error_occurred.emit(npc_id, "JSON 解析失败")
		return

	var text: String = json.data["choices"][0]["message"]["content"]
	_npc_data[npc_id].chat_history.append({"role": "assistant", "content": text})
	_process_special_tags(npc_id, text)
	response_received.emit(npc_id, text)


## 解析 [记忆:xxx] 和 [好感+N/-N] 标签
func _process_special_tags(npc_id: String, response: String) -> void:
	var data: Dictionary = _npc_data[npc_id]
	var changed: bool = false

	var mem_re: RegEx = RegEx.new()
	mem_re.compile("\\[记忆:\\s*(.+?)\\]")
	for m: RegExMatch in mem_re.search_all(response):
		var t: String = m.get_string(1).strip_edges()
		if t != "":
			data.memory.append(t)
			changed = true

	var aff_re: RegEx = RegEx.new()
	aff_re.compile("\\[好感([+-]\\d+)\\]")
	for m: RegExMatch in aff_re.search_all(response):
		var change: int = m.get_string(1).to_int()
		data.affection = clampi(data.affection + change, 0, 100)
		changed = true

	if changed:
		_save_memory(npc_id)

#endregion


#region 记忆文件管理

func _init_npc_data(npc_id: String) -> void:
	if _npc_data.has(npc_id):
		return
	_npc_data[npc_id] = {"memory": [], "affection": 50, "chat_history": []}
	_load_memory(npc_id)


func _load_memory(npc_id: String) -> void:
	var path: String = MEMORY_DIR + npc_id + "_memory.json"
	if not FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return
	var data: Variant = json.data
	if data is Dictionary:
		_npc_data[npc_id] = {
			"memory": data.get("memory", []),
			"affection": data.get("affection", 50),
			"chat_history": [],
		}


func _save_memory(npc_id: String) -> void:
	var data: Dictionary = _npc_data[npc_id]
	var save: Dictionary = {"memory": data.memory, "affection": data.affection}
	var file: FileAccess = FileAccess.open(MEMORY_DIR + npc_id + "_memory.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(save, "\t"))

#endregion
