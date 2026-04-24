extends Node

# 存储格式: {"萝卜": {"amount": 2, "icon": Texture2D}}
var inventory: Dictionary = {}

func add_item(item_name: String, amount: int, icon: Texture2D):
	if inventory.has(item_name):
		inventory[item_name]["amount"] += amount
	else:
		inventory[item_name] = {"amount": amount, "icon": icon}
	print("仓库更新啦！当前内容: ", inventory)
