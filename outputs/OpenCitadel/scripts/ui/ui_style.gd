extends RefCounted
## DuskKeep 界面公共样式，见 Docs/UI_STYLE.md。新增界面显式 preload。
## 仅定义视觉参数。游戏数值、动作注册和可用条件由调用页面提供。

# 颜色按用途取名。实色基于成长盘概念图，底板另加轻微透明度。
const PANEL := Color("151d1ff5")
const HEADER := Color("1c3733")
const LINE := Color("526561")
const DIVIDER := Color("3c4a49")
const TEXT := Color("e5e7e3")
const SUBTLE := Color("abbab5")
const ACCENT := Color("98dab8")
const NUMBER := Color("f4d89a")
const SELECTED := Color("1d3c33")
const FOCUS := Color("e8f5ee")
const PRIMARY := Color("2a5145")
const SECONDARY := Color("1f2629")
const DISABLED := Color("192123")
const UNAVAILABLE := Color("ecaa94")

# Godot 1280 × 720 逻辑坐标。图案与点击区域分开处理。
const UNIT := 4
const GAP := 12
const PAD := 16
const TITLE_SIZE := 20
const BODY_SIZE := 17
const NOTE_SIZE := 15
const ICON_SIZE := 32
const NODE_SIZE := 48
const TOUCH_MIN := 48
const HEADER_HEIGHT := 36
const STROKE := 1.0

static func action_fill(primary: bool, enabled: bool) -> Color:
	if not enabled:
		return DISABLED
	return PRIMARY if primary else SECONDARY

static func action_edge(primary: bool, enabled: bool, focused: bool) -> Color:
	if not enabled:
		return DIVIDER
	if focused:
		return FOCUS
	return ACCENT if primary else LINE

## 保持可见图案居中。调用页需为相邻按钮预留空间并检查窗口边缘。
static func hit_rect(visual: Rect2, touch: bool) -> Rect2:
	if not touch:
		return visual
	var target := visual.size.max(Vector2.ONE * TOUCH_MIN)
	return Rect2(visual.position - (target - visual.size) * 0.5, target)
