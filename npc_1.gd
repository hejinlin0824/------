extends CharacterBody2D

## NPC AI Agent 脚本
## 集成随机漫步 + 玩家交互 + DeepSeek AI 对话

# --- NPC 身份设定 ---
@export var npc_id: String = "npc_1"
@export var npc_name: String = "侯沛远"
@export var personality: String = "码农，话少，办事靠谱"

# --- 漫步参数 ---
@export var speed: float = 60.0
@export var idle_min_time: float = 1.5
@export var idle_max_time: float = 4.0
@export var wander_radius: float = 120.0
@export var stuck_timeout: float = 1.0

# --- 交互参数 ---
@export var interact_distance: float = 40.0

# --- 内部引用 ---
@onready var agent: NavigationAgent2D = $NavigationAgent2D
@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var question_mark: Sprite2D = $QuestionMark
@onready var tooltip: Label = $TooltipCanvas/Tooltip

# --- 状态枚举 ---
enum State { IDLE, WALKING, TALKING }
var current_state: State = State.IDLE

# --- 内部变量 ---
var origin_position: Vector2
var idle_timer: float = 0.0
var stuck_timer: float = 0.0
var last_facing: String = "down"
var _player_nearby: bool = false
var dialogue_active: bool = false
var _dialogue_box: CanvasLayer = null


func _ready() -> void:
	origin_position = global_position
	agent.path_desired_distance = 4.0
	agent.target_desired_distance = 4.0
	question_mark.visible = false
	tooltip.visible = false

	var scene: PackedScene = load("res://dialogue_box.tscn")
	if scene:
		_dialogue_box = scene.instantiate()
		_dialogue_box.dialogue_ended.connect(_on_dialogue_ended)

	_enter_idle()


func _physics_process(delta: float) -> void:
	if dialogue_active:
		return

	if tooltip.visible:
		var screen_pos: Vector2 = get_global_transform_with_canvas().origin
		tooltip.global_position = Vector2(
			screen_pos.x - tooltip.size.x / 2,
			screen_pos.y - 50
		)

	_check_player_distance()

	match current_state:
		State.IDLE:
			_idle_update(delta)
		State.WALKING:
			_walking_update(delta)


func _unhandled_input(event: InputEvent) -> void:
	if dialogue_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E and _player_nearby:
			_start_dialogue()
			get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_check_mouse_click()


#region 玩家距离检测

func _check_player_distance() -> void:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	var was_nearby: bool = _player_nearby
	_player_nearby = false

	for p: Node in players:
		if global_position.distance_to(p.global_position) < interact_distance:
			_player_nearby = true
			break

	if _player_nearby and not was_nearby:
		_enter_idle()
		question_mark.visible = true
	elif not _player_nearby and was_nearby:
		question_mark.visible = false
		tooltip.visible = false


func _check_mouse_click() -> void:
	var mouse_pos: Vector2 = get_global_mouse_position()
	if global_position.distance_to(mouse_pos) < 30.0:
		tooltip.visible = not tooltip.visible
		_update_tooltip()
	else:
		tooltip.visible = false


func _update_tooltip() -> void:
	var state_str: String = "talking" if dialogue_active else ("walking" if current_state == State.WALKING else "idle")
	tooltip.text = NpcAi.get_status_description(npc_id, npc_name, personality, state_str)

#endregion


#region 状态逻辑

func _idle_update(delta: float) -> void:
	if _player_nearby:
		return
	idle_timer -= delta
	if idle_timer <= 0.0:
		_pick_random_target()


func _walking_update(delta: float) -> void:
	if agent.is_navigation_finished():
		_enter_idle()
		return

	var next_pos: Vector2 = agent.get_next_path_position()
	var direction: Vector2 = global_position.direction_to(next_pos)

	if global_position.distance_to(origin_position) > wander_radius:
		direction = global_position.direction_to(origin_position)

	velocity = direction * speed
	move_and_slide()

	if velocity.length() < 1.0:
		stuck_timer += delta
		if stuck_timer >= stuck_timeout:
			_pick_random_target()
			return
	else:
		stuck_timer = 0.0

	_update_animation(velocity)

#endregion


#region 状态切换

func _enter_idle() -> void:
	current_state = State.IDLE
	velocity = Vector2.ZERO
	stuck_timer = 0.0
	anim.play("idle")
	idle_timer = randf_range(idle_min_time, idle_max_time)


func _pick_random_target() -> void:
	var target: Vector2 = origin_position + Vector2(
		randf_range(-wander_radius, wander_radius),
		randf_range(-wander_radius, wander_radius)
	)
	agent.target_position = target
	await get_tree().process_frame
	if agent.is_navigation_finished():
		_enter_idle()
		return
	current_state = State.WALKING
	stuck_timer = 0.0

#endregion


#region 对话系统

func _start_dialogue() -> void:
	if dialogue_active or _dialogue_box == null:
		return

	dialogue_active = true
	current_state = State.TALKING
	velocity = Vector2.ZERO
	question_mark.visible = false
	tooltip.visible = false

	# 面向玩家 + 设置对话状态
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		var dir: Vector2 = global_position.direction_to((players[0] as Node2D).global_position)
		if abs(dir.x) > abs(dir.y):
			_play_anim("left" if dir.x < 0 else "right")
		else:
			_play_anim("down" if dir.y > 0 else "up")
	for p: Node in players:
		if "dialogue_active" in p:
			p.dialogue_active = true

	get_tree().root.add_child(_dialogue_box)
	_dialogue_box.open_dialogue(npc_id, npc_name, personality)


func _on_dialogue_ended() -> void:
	dialogue_active = false
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	for p: Node in players:
		if "dialogue_active" in p:
			p.dialogue_active = false
	if _dialogue_box and _dialogue_box.get_parent():
		_dialogue_box.get_parent().remove_child(_dialogue_box)
	_enter_idle()

#endregion


#region 动画控制

func _update_animation(actual_velocity: Vector2) -> void:
	if actual_velocity.length() < 1.0:
		return
	var direction: Vector2 = actual_velocity.normalized()
	if abs(direction.x) > abs(direction.y):
		_play_anim("right" if direction.x > 0 else "left")
	else:
		_play_anim("down" if direction.y > 0 else "up")


func _play_anim(anim_name: String) -> void:
	if anim.animation != anim_name:
		anim.play(anim_name)
		last_facing = anim_name
	elif not anim.is_playing():
		anim.play(anim_name)

#endregion
