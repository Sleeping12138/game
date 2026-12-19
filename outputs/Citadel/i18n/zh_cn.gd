extends RefCounted
## Semantic identifiers for action labels, story and interactions. Other menus
## use Chinese source strings as Godot translation keys, see TranslationServer.
const ACTIONS={"up":"前进","left":"左移","down":"后退","right":"右移","attack":"攻击","jump":"跳跃","roll":"翻滚",
	"s1":"技能一","s2":"技能二","s3":"技能三","ult":"战神降临","use":"互动","hp":"生命药水","mp":"魔法药水",
	"bag":"背包","map":"地图","stats":"属性","pause":"暂停 / 返回"}
const OBJECTS={"tablet":"读誓言碑","letter":"读换岗令","shop":"拜访商人","forge":"前往铁砧","altar":"查看献祭","chest":"选择宝箱","angel":"接受赐福","portal":"进入传送门","loot":"查看物品"}
const STORY={
	"prologue":"王城的钟已经停了。守门人仍在等你。",
	"tablet":"「最后一人离城前，我不卸甲。换岗钟声响起前，我不离开。」\n地图上鲜红的菱形，是誓言尚未熄灭之处。",
	"letter":"「钟声一响，由北门信使接替王座厅的守卫。」\n落款的蜡印完好无损。信使从未抵达。",
	"forge":"「你那把锈剑，曾属于守门人的旧卫队。」",
	"shop":"「药水能救命。城堡里可没有歇脚回血的好事。」",
	"story_end":"你带着守门人的誓言，踏上了下一段阶梯。"
}
