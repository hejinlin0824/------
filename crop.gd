extends Node2D

@export var data: CropData
var current_stage: int = 0
var is_watered: bool = false
var is_mature: bool = false

@onready var sprite = $Sprite2D
@onready var timer = $GrowthTimer

func initialize(crop_data: CropData):
	data = crop_data
	current_stage = 0
	sprite.texture = data.texture_stages[current_stage]
	timer.wait_time = data.days_to_grow_per_stage
	timer.timeout.connect(_on_growth_timer_timeout)

func water():
	if is_watered or is_mature: 
		return
	is_watered = true
	sprite.modulate = Color(0.7, 0.7, 0.7) # 变暗代表变湿润了
	timer.start()

func _on_growth_timer_timeout():
	if current_stage < data.texture_stages.size() - 1:
		current_stage += 1
		sprite.texture = data.texture_stages[current_stage]
		is_watered = false # 泥土干了，需要重浇水
		sprite.modulate = Color(1, 1, 1) # 恢复正常颜色
		
		if current_stage == data.texture_stages.size() - 1:
			is_mature = true
	timer.stop()

func harvest():
	if is_mature:
		InventoryManager.add_item(data.crop_name, data.yield_amount, data.harvest_icon)
		queue_free() # 销毁这棵植物
