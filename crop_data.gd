class_name CropData
extends Resource

@export var crop_name: String = "未命名植物"
@export var texture_stages: Array[Texture2D] # 存放种子、发芽、生长、成熟的 LPC 贴图
@export var days_to_grow_per_stage: float = 2.0 # 每个阶段所需的现实秒数（测试时设短一点）
@export var harvest_icon: Texture2D # 仓库里显示的图标
@export var yield_amount: int = 1 # 每次收获的数量
