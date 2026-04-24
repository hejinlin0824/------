extends CharacterBody2D
###
@onready var farm_layer = $"../FarmLayer"
@onready var ground_layer = $"../Grass"
var crop_scene = preload("res://crop.tscn")
var current_tool = "hoe" # 默认拿锄头。测试时按 1,2,3,4 切换 "hoe", "seed", "water", "hand"
var test_seed = preload("res://turnip_data.tres")

# 用字典记录哪个网格坐标种了东西，防止在同一个坑里种两次
var active_crops: Dictionary = {}
###
@export var speed: float = 200.0

## 对话中标志（NPC 会设置此变量）
var dialogue_active: bool = false

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("player")


func _physics_process(_delta: float) -> void:
	# 对话中禁止移动
	if dialogue_active:
		velocity = Vector2.ZERO
		return

	var direction: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if direction:
		velocity = direction * speed
		if abs(direction.x) > abs(direction.y):
			anim.play("right" if direction.x > 0 else "left")
		else:
			anim.play("front" if direction.y > 0 else "back")
	else:
		velocity = Vector2.ZERO
		anim.play("idle")

	move_and_slide()
	
func _unhandled_input(event):
	if dialogue_active: return # NPC 对话时禁止干农活
	
	# 简单的工具切换（测试用）
	if Input.is_key_pressed(KEY_1): current_tool = "hoe"
	if Input.is_key_pressed(KEY_2): current_tool = "seed"
	if Input.is_key_pressed(KEY_3): current_tool = "water"
	if Input.is_key_pressed(KEY_4): current_tool = "hand"
	
	# 鼠标左键点击
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		print("=== 鼠标点击 ===")
		print("current_tool = ", current_tool)
		var mouse_pos = get_global_mouse_position()
		var grid_pos = ground_layer.local_to_map(mouse_pos)
		print("mouse_pos = ", mouse_pos, "  grid_pos = ", grid_pos)
		
		match current_tool:
			"hoe":
				till_ground(grid_pos)
			"seed":
				plant_seed(grid_pos)
			"water":
				interact_with_crop(grid_pos, "water")
			"hand":
				interact_with_crop(grid_pos, "harvest")

func till_ground(grid_pos: Vector2i):
	print("--- till_ground 被调用 ---")
	var tile_data = ground_layer.get_cell_tile_data(grid_pos)
	if tile_data:
		var source_id = ground_layer.get_cell_source_id(grid_pos)
		var atlas_coords = ground_layer.get_cell_atlas_coords(grid_pos)
		print("source_id = ", source_id, "  atlas_coords = ", atlas_coords)
		print("is_tillable = ", tile_data.get_custom_data("is_tillable"))
	else:
		print("tile_data 为 null，该格子没有瓦片")
	if tile_data and tile_data.get_custom_data("is_tillable"):
		farm_layer.set_cell(grid_pos, 0, Vector2i(4, 13))
		print("锄地成功！")
	else:
		print("锄地失败：该瓦片不可耕种")

func plant_seed(grid_pos: Vector2i):
	# 必须在锄过的地上（FarmLayer 有瓦片），且坑里没东西
	if farm_layer.get_cell_source_id(grid_pos) != -1 and not active_crops.has(grid_pos):
		var new_crop = crop_scene.instantiate()
		new_crop.position = farm_layer.map_to_local(grid_pos) # 自动对齐到网格中心
		$"../".add_child(new_crop)
		new_crop.initialize(test_seed)
		active_crops[grid_pos] = new_crop

func interact_with_crop(grid_pos: Vector2i, action: String):
	if active_crops.has(grid_pos):
		var crop = active_crops[grid_pos]
		if action == "water":
			crop.water()
		elif action == "harvest":
			if crop.is_mature:
				crop.harvest()
				active_crops.erase(grid_pos) 
				# 收获后土地可以恢复原状：farm_layer.set_cell(grid_pos, -1)
