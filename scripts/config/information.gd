class_name ConfigInformation
extends RefCounted

# 单条原始情报记录. path 保存从根到当前节点的完整层级, content 是右侧只读正文.
class Entry extends RefCounted:
	var path: Array[String] = []
	var content := ""

# 组装后的树节点. 同级节点允许重名, 以保留原 Mission.txt 中重复的装饰性叶节点.
class Topic extends RefCounted:
	var name := ""
	var content := ""
	var has_content := false
	var children: Array[Topic] = []

	func first_child(child_name: String) -> Topic:
		for child in children:
			if child.name == child_name:
				return child
		return null

	func first_child_without_content(child_name: String) -> Topic:
		for child in children:
			if child.name == child_name and not child.has_content:
				return child
		return null

var _source := ""
var _entries: Array[Entry] = []
var _root: Topic

# load() 只校验 information.yaml 自身结构并保存原始记录, 不在读取阶段隐式组装树.
func load() -> void:
	var config_data := ConfigManager.load_yaml(Constants.CONFIG_INFORMATION_PATH)
	assert(config_data.has("information"), "情报配置缺少 information 段: %s" % Constants.CONFIG_INFORMATION_PATH)
	var raw_information = config_data.get("information", {})
	assert(raw_information is Dictionary, "情报配置 information 段不是对象: %s" % Constants.CONFIG_INFORMATION_PATH)
	var information_data := raw_information as Dictionary

	assert(information_data.get("source") is String, "情报配置 source 必须是字符串.")
	_source = str(information_data["source"]).strip_edges()
	assert(not _source.is_empty(), "情报配置 source 不能为空.")

	var raw_entries = information_data.get("entries", null)
	assert(raw_entries is Array, "情报配置 entries 必须是数组.")
	assert(not (raw_entries as Array).is_empty(), "情报配置 entries 不能为空.")

	_entries.clear()
	for entry_index in range((raw_entries as Array).size()):
		var raw_entry = (raw_entries as Array)[entry_index]
		assert(raw_entry is Dictionary, "情报配置条目必须是对象: index:%d" % entry_index)
		var entry_data := raw_entry as Dictionary
		var raw_path = entry_data.get("path", null)
		assert(raw_path is Array and not (raw_path as Array).is_empty(), "情报配置 path 必须是非空数组: index:%d" % entry_index)
		assert(entry_data.get("content") is String, "情报配置 content 必须是字符串: index:%d" % entry_index)

		var entry := Entry.new()
		for segment_index in range((raw_path as Array).size()):
			var raw_segment = (raw_path as Array)[segment_index]
			assert(raw_segment is String, "情报配置路径段必须是字符串: entry:%d segment:%d" % [entry_index, segment_index])
			var segment := str(raw_segment).strip_edges()
			assert(not segment.is_empty(), "情报配置路径段不能为空: entry:%d segment:%d" % [entry_index, segment_index])
			entry.path.append(segment)
		entry.content = str(entry_data["content"])
		_entries.append(entry)

# 情报配置没有跨表引用, 单表结构已在 load() 阶段完成校验.
func check() -> void:
	pass

# 按原记录首次出现顺序组装主题树. 子记录可能排在父记录之前, 因此中间节点允许先创建、后补正文.
func assemble() -> void:
	_root = Topic.new()
	for entry in _entries:
		var parent := _root
		for segment_index in range(entry.path.size()):
			var segment := entry.path[segment_index]
			var is_leaf := segment_index == entry.path.size() - 1
			var topic: Topic
			if is_leaf:
				topic = parent.first_child_without_content(segment)
			else:
				topic = parent.first_child(segment)
			if topic == null:
				topic = Topic.new()
				topic.name = segment
				parent.children.append(topic)
			parent = topic

		assert(not parent.has_content, "情报树节点正文重复: %s" % " -> ".join(entry.path))
		parent.content = entry.content
		parent.has_content = true

func get_source() -> String:
	_assert_assembled()
	return _source

func get_entry_count() -> int:
	_assert_assembled()
	return _entries.size()

func get_root() -> Topic:
	_assert_assembled()
	return _root

func _assert_assembled() -> void:
	assert(_root != null, "情报配置尚未组装.")
