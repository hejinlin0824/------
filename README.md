# 何锦琳的世界 — 项目记忆文档

> **本文档是 AI Agent 的项目上下文入口。每次新 session 开始时应先阅读本文档。**
> **任何功能变更都必须同步更新本文档对应章节。**

---

## 项目概述

| 项目 | 说明 |
|------|------|
| 名称 | 何锦琳的世界 |
| 类型 | 2D 像素风格探索/RPG 游戏 |
| 引擎 | Godot 4.6 |
| 渲染器 | GL Compatibility（兼容模式） |
| 物理引擎 | Jolt Physics（3D），2D 使用默认物理 |
| 视口分辨率 | 1920 × 1080 |
| 开发阶段 | 早期原型 |

---

## 目录结构

```
何锦琳的世界/
├── project.godot          # Godot 项目配置文件
├── icon.svg               # 项目图标
├── main_world.tscn        # 主世界场景（瓦片地图 + 玩家实例）
├── player.tscn            # 玩家场景（CharacterBody2D）
├── player.gd              # 玩家控制脚本
├── npc_1.tscn             # NPC1 场景（CharacterBody2D）
├── npc_1.gd               # NPC1 AI Agent 脚本（漫步 + 交互 + 对话）
├── npc_ai.gd              # 🤖 NPC AI 管理器（自动加载单例，DeepSeek API）
├── dialogue_box.tscn       # 💬 对话框 UI 场景（CanvasLayer）
├── dialogue_box.gd        # 💬 对话框 UI 脚本
├── crop_data.gd            # 🌱 作物数据类（CropData Resource）
├── crop.tscn               # 🌱 作物场景（Node2D + Sprite2D + Timer）
├── crop.gd                 # 🌱 作物逻辑脚本（生长、浇水、收获）
├── turnip_data.tres        # 🥔 土豆作物数据资源（4 阶段贴图）
├── inventory_manager.gd    # 🎒 背包管理器（自动加载单例 InventoryManager）
├── agent.md               # 📋 AI 项目记忆文档（本文件）
├── .clinerules            # 📋 AI 行为规则
├── AGENTS.md               # 📋 AI 行为规则（opencode）
├── img/
│   └── IttyBitty NPC 5.png  # 角色精灵图（16×16 像素，IttyBitty 风格）
└── tile/
	├── tileset_basic_terrain.png  # 基础地形瓦片集（12×32 可用瓦片）
	├── tileset_other.png          # 装饰/杂项瓦片集（23×31 可用瓦片，内容最丰富）
	├── tileset_mountains.png      # 山地瓦片集
	├── tileset_mountains2.png     # 山地瓦片集 2（未使用）
	├── tileset_water_animated.png # 水面动画瓦片集（3×24 可用瓦片）
	├── Set1_Ourdoor_Decoration.png # 户外装饰集（大型精灵图）
	├── water.png                  # 水面瓦片（静态，3×3 可用瓦片）
	├── watergrass.png             # 水草瓦片（3×3 可用瓦片）
	├── bridges.png                # 桥梁瓦片（6×3 可用瓦片）
	├── barel.png                  # 木桶装饰
	├── crate.png                  # 箱子装饰
	├── gate.png                   # 栅栏门装饰
	├── house.png                  # 房屋 1（用于 zhuangshi 装饰层）
	├── house2.png                 # 房屋 2
	├── house3.png                 # 房屋 3
	├── tree.png                   # 树木 1（用于 treesandothers 层）
	├── tree2.png                  # 树木 2
	└── crops.png                  # 🌱 作物精灵图集（土豆等作物的生长阶段贴图）
```

---

## 渲染层定义（2D Render Layers）

| 层编号 | 层名称 | 用途 |
|--------|--------|------|
| 1 | Player | 玩家角色 |
| 2 | Ground | 地面瓦片 |
| 3 | Grass | 草地瓦片 |
| 4 | zhuangshi | 装饰物 |
| 5 | Ground1 | 地面层 1 |
| 6 | Ground2 | 地面层 2 |

> ⚠️ **注意**：以上是渲染层（`2d_render`），用于控制哪些相机可见哪些节点，**不是物理碰撞层**。物理碰撞层在各个 `TileSet` 和 `CharacterBody2D` 中单独配置。

## 物理碰撞层定义（2D Physics Layers）

| 层编号 | 层名称 | 用途 |
|--------|--------|------|
| 1 | 角色 | Player、NPC 等 CharacterBody2D |
| 2 | 地形 | 基础地形瓦片碰撞 |
| 3 | 地形装饰 | 地形 + 装饰混合瓦片碰撞 |
| 4 | 树木装饰 | 树木、装饰物瓦片碰撞 |

### CharacterBody2D 碰撞（Player / NPC）

| 节点 | collision_layer | collision_mask | 含义 |
|------|----------------|----------------|------|
| Player | 1（角色） | 9 = 1+8（角色 + 树木装饰） | 存在于角色层，检测角色互碰 + 树木装饰碰撞 |
| NPC1 | 1（角色） | 9 = 1+8（角色 + 树木装饰） | 存在于角色层，检测角色互碰 + 树木装饰碰撞 |

> ⚠️ **重要 — 实例覆盖陷阱**：在 `main_world.tscn` 中实例化子场景时，如果直接在主场景中修改了实例的碰撞属性，Godot 会产生 **instance override**（实例覆盖），写入 `main_world.tscn` 中并**覆盖**子场景的原始值。这会导致子场景中的配置形同虚设。
> - **正确做法**：修改碰撞配置时，必须**双击打开子场景**（如 `player.tscn`）来修改，而不是在主场景中选择实例节点修改。
> - **排查方法**：如果碰撞异常，检查 `main_world.tscn` 中实例节点是否有 `collision_layer` / `collision_mask` 的覆盖行。

### TileSet 物理碰撞层（瓦片地图）

各 TileSet 的 `physics_layer_0/collision_layer` 定义瓦片碰撞体存在于哪个物理层：

| TileSet | 使用层 | collision_layer | 碰撞多边形数 | 说明 |
|---------|--------|----------------|-------------|------|
| TileSet_whfra | Ground | 8（树木装饰） | 47 | 地形瓦片碰撞（基础地形 + 水面自定义多边形） |
| TileSet_7ktct | Grass | 8（树木装饰） | 250 | 地形+装饰瓦片碰撞（基础地形完整矩形 + 水面 + 动画水面） |
| TileSet_vqk0m | zhuangshi | 8（树木装饰） | 173 | 树木、装饰物碰撞（tileset_other 自定义多边形 + 水面碰撞） |
| TileSet_wly0c | treesandothers | 8（树木装饰） | 0 | 树木装饰（Set1_Ourdoor_Decoration + 动画水面 + 木桶，暂无碰撞配置） |

> 注意：所有 TileSet 的碰撞层已统一为第 4 层（collision_layer=8），Player/NPC 的 `collision_mask=9` 可检测到所有瓦片碰撞。

---

## 场景架构

### main_world.tscn（主世界场景）

- 使用 `TileMapLayer` 构建瓦片地图
- 场景文件约 7790 行
- 节点层级顺序：Ground → Grass → **FarmLayer** → zhuangshi → NPC1 → Player → treesandothers → NavigationRegion2D
- **FarmLayer**：空的 TileMapLayer，用于存储玩家锄地后的耕地瓦片（由 player.gd 动态写入）
- 外部引用的瓦片集纹理资源（ext_resource）：
  - Source `1_uoqbt`：`tileset_basic_terrain.png` — 基础地形
  - Source `2_8i6ae`：`water.png` — 水面（静态）
  - Source `2_43o5b`：`tileset_other.png` — 装饰/杂项
  - Source `3_3etub`：`tileset_mountains.png` — 山地（被引用但未在当前 TileSet 中使用）
  - Source `4_aac4l`：`Set1_Ourdoor_Decoration.png` — 户外装饰集
  - Source `4_v7yd6`：`tileset_water_animated.png` — 水面动画
  - Source `5_7ktct`：`tree.png` — 树木
  - Source `6_wly0c`：`house.png` — 房屋
  - Source `8_7ktct`：`barel.png` — 木桶
  - Source `9_xftef`：`bridges.png` — 桥梁
- 内嵌 TileSet 资源（sub_resource）：
  - **TileSet_whfra**（Ground 层）— source 0: tileset_basic_terrain, source 1: water
  - **TileSet_7ktct**（Grass 层）— source 0: tileset_basic_terrain(含碰撞), source 1: water(含碰撞), source 2: Set1_Ourdoor_Decoration, source 3: tileset_water_animated(含碰撞)
  - **TileSet_vqk0m**（zhuangshi 层）— source 0: tileset_other(含碰撞), source 1: tileset_other(含碰撞), source 2: tileset_basic_terrain, source 3: house, source 4: tileset_other, source 5: tree, source 6: bridges, source 7: water(含碰撞)
  - **TileSet_wly0c**（treesandothers 层）— source 0: Set1_Ourdoor_Decoration, source 1: tileset_water_animated, source 2: barel
- 实例化了 `player.tscn`、`npc_1.tscn`
- 包含 `NavigationRegion2D`（导航区域）
- Player 初始位置：(1070, 874)

### player.tscn（玩家场景）

节点树：
```
Player (CharacterBody2D)
├── AnimatedSprite2D      # 角色动画，texture_filter=3（像素过滤）
├── CollisionShape2D      # 胶囊碰撞体，半径 2，高度 9
└── Camera2D              # 跟随相机，5 倍缩放
```

关键配置：
- `collision_mask = 9`（检测角色 + 树木装饰），**缺少 `collision_layer = 1`**（NPC 无法检测到玩家）
- 碰撞体：胶囊形，半径 2，高度 9，偏移 (0, 2.5)
- 速度：`speed = 100.0`（场景导出值覆盖脚本默认值 200.0）
- 相机限制范围：左 0，上 0，右 1920，下 1080
- 相机开启 `limit_smoothed`

动画列表（均来自 `IttyBitty NPC 5.png`，16×16 精灵区域）：

| 动画名 | 帧数 | 速率(FPS) | 说明 |
|--------|------|-----------|------|
| idle | 1 | 5 | 待机（使用 front 第 2 帧） |
| front | 3 | 10 | 面向屏幕行走（y=0 行） |
| back | 3 | 10 | 背对屏幕行走（y=3 行） |
| left | 3 | 10 | 向左行走（y=1 行） |
| right | 3 | 10 | 向右行走（y=2 行） |

### npc_1.tscn（NPC1 场景）

节点树：
```
NPC1 (CharacterBody2D)
├── AnimatedSprite2D      # 角色动画，texture_filter=3
├── CollisionShape2D      # 矩形碰撞体 12×10，偏移 (0, 3)
├── NavigationAgent2D     # 导航代理，path/target_desired_distance=4.0
├── QuestionMark          # 问号图标（玩家靠近时显示），Sprite2D，偏移 (0, -14)
└── Tooltip               # 状态提示标签（鼠标点击NPC显示），Label，居中对齐
```

关键配置：
- 使用与玩家不同的精灵区域（从第 6 列开始，同一张精灵图的不同角色）
- 碰撞体为矩形，尺寸 12×10，偏移 (0, 3)
- `collision_layer = 1`（角色），`collision_mask = 9`（检测角色 + 树木装饰）
- 已挂载 `npc_1.gd` 脚本
- NPC 身份预设：`npc_id="npc_1"`, `npc_name="侯沛远"`, `personality="码农，话少，办事靠谱"`

### dialogue_box.tscn（对话框 UI 场景）

节点树：
```
DialogueBox (CanvasLayer, layer=10)
└── Panel                  # 底部对话框面板
	└── MarginContainer    # 内边距 20/15
		└── VBox
			├── NPCName    # NPC 名字标签
			├── Affection  # 好感度标签
			├── HSeparator # 分隔线
			├── ScrollContainer
			│   └── ChatLog    # 聊天记录容器（VBoxContainer）
			├── HBox
			│   ├── Input      # 消息输入框（LineEdit）
			│   ├── SendBtn    # 发送按钮
			│   └── EndBtn     # 结束对话按钮
			└── LoadingLabel   # "正在思考..."提示
```

关键配置：
- CanvasLayer layer=10，保证在所有游戏内容之上
- 默认隐藏，通过 `open_dialogue()` 打开
- 发送信号：`dialogue_ended`

动画列表（均来自 `IttyBitty NPC 5.png`，从第 6 列开始的 16×16 精灵区域）：

| 动画名 | 帧数 | 速率(FPS) | 循环 | 说明 |
|--------|------|-----------|------|------|
| idle | 1 | 5 | 否 | 待机 |
| down | 3 | 10 | 否 | 向下行走 |
| up | 3 | 10 | 否 | 向上行走 |
| left | 3 | 10 | 否 | 向左行走 |
| right | 3 | 10 | 否 | 向右行走 |

---

## 脚本说明

### player.gd

- **挂载节点**：`Player (CharacterBody2D)`
- **功能**：四方向移动 + 方向动画切换 + 对话冻结 + 农耕系统（锄地/播种/浇水/收获）
- **导出变量**：`speed: float = 200.0`（场景中覆盖为 100.0）
- **公开变量**：`dialogue_active: bool = false`（NPC 对话时会设为 true，禁止移动）
- **内部引用**：
  - `@onready var farm_layer = $"../FarmLayer"` — 耕地层
  - `@onready var ground_layer = $"../Grass"` — 草地层（耕种检测目标）
- **预加载资源**：`crop_scene = preload("res://crop.tscn")`、`test_seed = preload("res://turnip_data.tres")`
- **工具系统**：`current_tool` 变量（默认 `"hoe"`），按 1-4 键通过 `_input` 事件切换 `"hoe"`/`"seed"`/`"water"`/`"hand"`
- **内部数据**：`active_crops: Dictionary` — 记录网格坐标到作物实例的映射，防止重复种植
- **移动逻辑**：
  1. `dialogue_active` 为 true 时禁止移动
  2. `Input.get_vector()` 获取方向输入，按主轴方向播放动画
  3. 无输入时播放 `idle` 动画，调用 `move_and_slide()`
- **工具切换**（`_input`，`InputEventKey`）：按 1/2/3/4 切换锄头/播种/浇水/收获
- **农耕逻辑**（`_input`，对话时禁止）：
  1. 鼠标左键点击 → 获取鼠标全局坐标 → 转为 **Grass 层**网格坐标
  2. `hoe` 模式：检查 **Grass 层**瓦片 `is_tillable` 自定义数据 + 距离限制（玩家周围 3 格内），满足则在 FarmLayer 放置耕地瓦片 `Vector2i(4, 13)`
  3. `seed` 模式：检查 FarmLayer 有瓦片且未种植，实例化作物并初始化
  4. `water` 模式：对目标格子的作物浇水（触发生长计时器）
  5. `hand` 模式：收获成熟作物，收获后从 `active_crops` 移除
- **注意**：工具切换和鼠标操作均在 `_input` 中处理（非 `_unhandled_input`），因为鼠标事件会被其他节点消费

### npc_1.gd

- **挂载节点**：`NPC1 (CharacterBody2D)`
- **功能**：NPC AI Agent（随机漫步 + 玩家交互 + DeepSeek AI 对话）
- **依赖**：场景中需有 `NavigationAgent2D`、`QuestionMark`、`Tooltip` 子节点；自动加载单例 `NpcAi`；`dialogue_box.tscn`
- **导出变量**：
  - `npc_id: String = "npc_1"` — 唯一标识（记忆文件命名用）
  - `npc_name: String = "侯沛远"` — NPC 名字
  - `personality: String = "码农，话少，办事靠谱"` — 性格描述
  - `speed: float = 60.0` — 移动速度
  - `idle_min_time: float = 1.5` — 最短待机时间
  - `idle_max_time: float = 4.0` — 最长待机时间
  - `wander_radius: float = 120.0` — 随机游走半径
  - `stuck_timeout: float = 1.0` — 卡住超时
  - `interact_distance: float = 40.0` — 交互触发距离
- **状态机**：`IDLE` → `WALKING` → 循环，`TALKING` 为对话状态（打断漫步）
- **交互逻辑**：
  1. 每帧检测与 `player` 组节点的距离
  2. 玩家靠近 → NPC 停下，显示问号 `QuestionMark`
  3. 按 E 键（`ui_accept`）→ 进入对话：NPC 面向玩家，打开对话框，冻结玩家移动
  4. 鼠标点击 NPC → 切换显示/隐藏状态提示 `Tooltip`（文字由 `NpcAi.get_status_description()` 生成）
  5. 对话结束 → 恢复漫步，解除玩家冻结
- **动画控制**：同前，兼容 `loop:false`

### npc_ai.gd（自动加载单例 NpcAi）

- **类型**：Node，自动加载为 `NpcAi`
- **功能**：DeepSeek API 调用、NPC 记忆文件读写、好感度管理
- **API 配置**：DeepSeek Chat (`deepseek-chat`)，`temperature=0.8`，`max_tokens=300`
- **记忆系统**：
  - 记忆文件存储在 `user://npc_memory/{npc_id}_memory.json`
  - 每个文件包含 `memory`（字符串数组）和 `affection`（0-100 整数）
  - 聊天历史不持久化，每次启动清空
- **AI 标签协议**：
  - `[记忆:xxx]` — AI 回复中的记忆标记，自动提取存入文件
  - `[好感+N]` / `[好感-N]` — 好感度变更标记，自动解析并更新
  - 对话框显示时自动清除这些标记
- **信号**：`response_received(npc_id, text)`、`error_occurred(npc_id, error_msg)`
- **公开方法**：
  - `send_message(npc_id, npc_name, personality, user_message)` — 发送聊天消息
  - `get_affection(npc_id)` — 获取好感度
  - `get_status_description(npc_id, npc_name, personality, state)` — 基于性格生成状态描述

### dialogue_box.gd

- **挂载节点**：`DialogueBox (CanvasLayer)`
- **功能**：聊天 UI 管理
- **信号**：`dialogue_ended` — 对话结束时发出
- **公开方法**：`open_dialogue(npc_id, npc_name, personality)` / `close_dialogue()`
- **逻辑流程**：
  1. 打开时清空聊天记录，显示 NPC 名字和好感度
  2. 玩家输入消息 → 显示蓝色气泡 → 调用 `NpcAi.send_message()`
  3. 收到回复 → 清理标记 → 显示黄色气泡 → 更新好感度
  4. 请求中显示"正在思考..."，禁用输入
  5. 点击"结束对话"→ 关闭并发送 `dialogue_ended` 信号

### crop_data.gd（作物数据类 CropData）

- **类型**：`class_name CropData extends Resource`
- **功能**：定义作物的静态数据，以 `.tres` 资源文件形式存在
- **导出变量**：
  - `crop_name: String = "未命名植物"` — 作物名称
  - `texture_stages: Array[Texture2D]` — 各生长阶段的贴图数组（种子→发芽→生长→成熟）
  - `days_to_grow_per_stage: float = 2.0` — 每阶段所需的现实秒数（测试用）
  - `harvest_icon: Texture2D` — 背包中显示的图标
  - `yield_amount: int = 1` — 每次收获数量

### crop.gd（作物逻辑脚本）

- **挂载节点**：`Crop (Node2D)`
- **功能**：作物实例逻辑（浇水 → 生长 → 成熟 → 收获）
- **导出变量**：`data: CropData` — 作物数据资源
- **内部状态**：
  - `current_stage: int = 0` — 当前生长阶段索引
  - `is_watered: bool = false` — 是否已浇水
  - `is_mature: bool = false` — 是否已成熟
- **子节点引用**：`$Sprite2D`、`$GrowthTimer`（Timer，one_shot）
- **公开方法**：
  - `initialize(crop_data)` — 初始化作物（设置贴图、计时器）
  - `water()` — 浇水（sprite 变暗表示湿润，启动生长计时器）
  - `harvest()` — 收获（调用 `InventoryManager.add_item()` 后销毁自身）
- **生长流程**：计时器到时 → 进入下一阶段 → 更新贴图 → 重置浇水状态 → 最后阶段标记成熟

### inventory_manager.gd（自动加载单例 InventoryManager）

- **类型**：Node，自动加载为 `InventoryManager`
- **功能**：简单的背包/仓库管理
- **数据结构**：`inventory: Dictionary` — 格式 `{"物品名": {"amount": int, "icon": Texture2D}}`
- **公开方法**：
  - `add_item(item_name, amount, icon)` — 添加物品（已存在则叠加数量，否则新建条目）

### turnip_data.tres（土豆作物数据资源）

- **类型**：`CropData` 资源
- **作物名称**：土豆
- **生长阶段**：4 阶段（来源 `crops.png` 图集的 AtlasTexture）
  - 阶段 0：种子（11×7，坐标 11,52）
  - 阶段 1：发芽（18×15，坐标 7,110）
  - 阶段 2：生长（19×21，坐标 7,167）
  - 阶段 3：成熟（32×32，坐标 0,224）
- **收获图标**：32×32（坐标 0,224）
- **每阶段生长时间**：2.0 秒
- **产量**：1

---

## 开发进度

### 已完成 ✅
- [x] 项目基础框架搭建
- [x] 玩家四方向移动（方向键控制）
- [x] 玩家方向动画切换（idle/front/back/left/right）
- [x] 瓦片地图铺设（基础地形 + 装饰物）
- [x] 相机跟随玩家 + 边界限制 + 平滑
- [x] NPC1 场景创建 + 随机漫步脚本（基于 NavigationAgent2D）
- [x] Player 和 NPC 碰撞配置（mask=9）
- [x] NPC AI Agent 系统（DeepSeek API 对话 + 记忆 + 好感度）
- [x] 对话框 UI（底部面板，输入框 + 发送 + 结束对话）
- [x] NPC 交互（靠近显示问号，E键对话，鼠标点击看状态）
- [x] 对话时冻结玩家移动
- [x] 瓦片碰撞层统一（所有 TileSet collision_layer=8）
- [x] 种植系统（锄地/播种/浇水/收获 + 作物生长 + 背包管理）

### 待做 ❌
- [ ] ESC 键关闭对话（当前只能点按钮）
- [ ] 音效与背景音乐
- [ ] 场景切换 / 多地图支持
- [ ] 游戏性内容（任务、物品、剧情等）

---

## 已知问题

| # | 问题描述 | 严重程度 | 状态 |
|---|----------|----------|------|
| 1 | ~~Ground 层瓦片碰撞层与 Player mask 不匹配~~ → 已修复（TileSet_whfra collision_layer 从 2 改为 8） | ~~高~~ | 已修复 |
| 2 | ~~Grass 层（TileSet_7ktct）collision_layer=4 与 Player mask 不匹配~~ → 已修复（改为 8） | ~~中~~ | 已修复 |
| 3 | `tileset_mountains.png` 被引用为外部资源但未在 TileSet 中使用 | 低 | 待确认 |
| 4 | `tileset_mountains2.png` 未在任何场景中引用 | 低 | 待确认 |
| 5 | `player.tscn` 缺少 `collision_layer=1`，NPC 无法检测到玩家（NPC 用 mask=9 只检测第1+4层，玩家无 collision_layer 则不存在于第1层） | 高 | 待修复 |
| 6 | ~~FarmLayer 没有绑定 TileSet~~ → 已修复（绑定包含耕地瓦片的 TileSet） | ~~高~~ | 已修复 |
| 7 | ~~Ground 层 TileSet 未配置 `is_tillable` 自定义数据~~ → 已修复：改为在 Grass 层的 TileSet_7ktct 上配置，草地可耕种、水面不可耕种 | ~~高~~ | 已修复 |

---

## 开发约定

- 脚本语言：GDScript
- 代码注释：中文
- 像素风格：角色 16×16，使用 `texture_filter = 3`（Nearest Mipmap）保持像素锐利
- 移动使用 `CharacterBody2D` + `move_and_slide()` 模式
- 动画使用 `AnimatedSprite2D`（非 `AnimationPlayer`）
- **碰撞配置必须修改子场景**：禁止在主场景中直接修改实例的 `collision_layer` / `collision_mask`，避免产生 instance override 导致配置被覆盖

---

## 更新日志

| 日期 | 更新内容 |
|------|----------|
| 2026-04-23 | 初始版本：记录项目现状，完成基础框架搭建阶段 |
| 2026-04-23 | 新增 NPC1 场景 + npc_1.gd 随机漫步脚本（基于 NavigationAgent2D） |
| 2026-04-23 | 修复 NPC 动画僵硬（loop:false 兼容）、撞墙卡住（卡住检测+自动重选路径） |
| 2026-04-23 | 修复 NPC 停止后显示行走最后一帧，改为正确播放 idle 动画 |
| 2026-04-23 | 配置 Player 和 NPC 碰撞：两者 mask=9，互相碰撞且都挡在 zhuangshi 层 |
| 2026-04-23 | 新增 NPC AI Agent 系统：npc_ai.gd（DeepSeek API+记忆+好感度）、dialogue_box（UI）、npc_1.gd 重写（交互+对话） |
| 2026-04-23 | 修复：Tooltip 字号调小(14px)、闪烁(改单次点击)、NPC 抽搐(无导航区域时保持idle)、E 键交互(改用 KEY_E) |
| 2026-04-24 | 修复：Player 和 NPC1 碰撞丢失（显式添加 collision_layer=1 到 .tscn 文件） |
| 2026-04-24 | 修复：Player/NPC 碰撞再次丢失（根因是 main_world.tscn 中 instance override 覆盖了子场景的 collision_mask 为错误值，已修正为 9） |
| 2026-04-24 | 文档：修正渲染层定义（第6层为 Ground2 非 Ground1）、新增物理碰撞层配置章节、新增实例覆盖陷阱警告、新增开发约定 |
| 2026-04-24 | 配置：为物理碰撞层添加命名（角色/地形/地形装饰/树木装饰），与渲染层一样可在编辑器中直观识别 |
| 2026-04-24 | 地图大幅扩展（main_world.tscn 2150→7458 行）：新增 5 个瓦片素材（water、tileset_water_animated、Set1_Ourdoor_Decoration、watergrass、bridges）；4 个 TileSet source 大量扩充；新增 470 个瓦片碰撞多边形（Ground 47、Grass 250、zhuangshi 173） |
| 2026-04-24 | 文档：新增 AGENTS.md（opencode 项目规则，与 .clinerules 同步）；更新目录结构、场景架构、碰撞层配置、已知问题 |
| 2026-04-24 | 修复：Ground 层碰撞与 Player 不匹配（TileSet_whfra collision_layer 从 2 改为 8，与 Player mask=9 对齐） |
| 2026-04-24 | 修复：Grass 层碰撞与 Player 不匹配（TileSet_7ktct collision_layer 从 4 改为 8，统一所有瓦片碰撞到第4层） |
| 2026-04-24 | 新增种植系统：crop_data.gd（作物数据类）、crop.tscn+crop.gd（作物场景/逻辑）、turnip_data.tres（土豆数据）、inventory_manager.gd（背包管理自动加载单例）；player.gd 大幅改动（工具系统 + 锄地/播种/浇水/收获）；main_world.tscn 新增 FarmLayer |
| 2026-04-24 | 配置：player.tscn 碰撞体改小（胶囊半径2/高度9）、速度改为100、Player 初始位置改为(1070,874)；新增自动加载 InventoryManager |
| 2026-04-24 | 修复：锄地检测目标从 Ground 层改为 Grass 层；配置 Grass 层 TileSet_7ktct 的 `is_tillable` 自定义数据（草地可耕种、水面不可）；FarmLayer 绑定 TileSet（含耕地瓦片，坐标 Vector2i(4,13)） |
| 2026-04-24 | 修复：工具切换从 `_unhandled_input` 的轮询方式改为 `_input` 事件驱动（`InputEventKey`），解决按键和鼠标点击在同一帧冲突的问题；新增耕种距离限制（玩家周围 3 格内） |
| 2026-04-24 | 修复：清除 main_world.tscn 中 FarmLayer TileSet 残留的 terrain 配置数据（`terrain=0` 行），解决 `set_terrain` 断言报错 |
