@tool
class_name MakeCharacterLosslessYamlDocument
extends RefCounted

# 角色编辑器只修改已有条目的叶子字段. 写回时按 ID 定位原始文本块,
# 逐行替换真正变化的标量, 从而保留注释、空行、字段顺序、条目顺序和换行风格.

enum Kind {
    CHARACTER,
    SPRITE,
}

var kind := Kind.CHARACTER
var file_path := ""
var source_text := ""
var original_data: Dictionary = {}
var data: Dictionary = {}
var source_fingerprint := ""
var last_error := ""

func load_file(path: String, document_kind: Kind) -> Error:
    if not FileAccess.file_exists(path):
        return _fail("配置文件不存在: %s" % path, ERR_FILE_NOT_FOUND)
    return load_text(FileAccess.get_file_as_string(path), document_kind, path)

func load_text(text: String, document_kind: Kind, path := "") -> Error:
    var parsed := _parse_yaml(text, path if not path.is_empty() else "内存YAML")
    if parsed.has("error"):
        return _fail(str(parsed["error"]), ERR_PARSE_ERROR)
    kind = document_kind
    file_path = path
    source_text = text
    original_data = (parsed["data"] as Dictionary).duplicate(true)
    data = original_data.duplicate(true)
    source_fingerprint = text.sha256_text()
    var entries := collect_entries(data)
    if entries.has("error"):
        return _fail(str(entries["error"]), ERR_INVALID_DATA)
    var ranges := _scan_source_entry_ranges(text)
    if ranges.has("error"):
        return _fail(str(ranges["error"]), ERR_INVALID_DATA)
    var source_ids: Dictionary = {}
    for range_data in ranges["ranges"]:
        var entry_id := int(range_data["id"])
        if source_ids.has(entry_id):
            return _fail("源文件条目ID重复: %d" % entry_id, ERR_INVALID_DATA)
        source_ids[entry_id] = true
    var entry_by_id := entries["entry_by_id"] as Dictionary
    if source_ids.size() != entry_by_id.size():
        return _fail(
            "源文本条目数量与YAML解析结果不一致: source=%d parsed=%d" % [
                source_ids.size(), entry_by_id.size()
            ],
            ERR_INVALID_DATA
        )
    for raw_entry_id in entry_by_id.keys():
        if not source_ids.has(int(raw_entry_id)):
            return _fail(
                "YAML条目无法在源文本中定位: %d" % int(raw_entry_id),
                ERR_INVALID_DATA
            )
    last_error = ""
    return OK

func is_dirty() -> bool:
    return data != original_data

func has_external_change() -> bool:
    if file_path.is_empty() or not FileAccess.file_exists(file_path):
        return true
    return FileAccess.get_file_as_string(file_path).sha256_text() != source_fingerprint

func render() -> Dictionary:
    if not is_dirty():
        return {"text": source_text}
    var split_result := _split_lines_preserving_endings(source_text)
    var lines := split_result["lines"] as Array[String]
    var endings := split_result["endings"] as Array[String]
    var range_result := _scan_normalized_entry_ranges(lines)
    if range_result.has("error"):
        return range_result
    var original_entries := collect_entries(original_data)
    var current_entries := collect_entries(data)
    if original_entries.has("error"):
        return original_entries
    if current_entries.has("error"):
        return current_entries
    var original_by_id := original_entries["entry_by_id"] as Dictionary
    var current_by_id := current_entries["entry_by_id"] as Dictionary
    if original_by_id.keys() != current_by_id.keys():
        return {"error": "编辑器不允许新增、删除或重排条目."}

    var rendered_lines: Array[String] = []
    var rendered_endings: Array[String] = []
    var cursor := 0
    for range_data in range_result["ranges"]:
        var start := int(range_data["start"])
        var end := int(range_data["end"])
        var entry_id := int(range_data["id"])
        while cursor < start:
            rendered_lines.append(lines[cursor])
            rendered_endings.append(endings[cursor])
            cursor += 1
        var block: Array[String] = []
        var block_endings: Array[String] = []
        for line_index in range(start, end):
            block.append(lines[line_index])
            block_endings.append(endings[line_index])
        var rendered_block := _render_entry_block(
            block,
            block_endings,
            original_by_id.get(entry_id, {}),
            current_by_id.get(entry_id, {}),
            entry_id
        )
        if rendered_block.has("error"):
            return rendered_block
        rendered_lines.append_array(rendered_block["lines"])
        rendered_endings.append_array(rendered_block["endings"])
        cursor = end
    while cursor < lines.size():
        rendered_lines.append(lines[cursor])
        rendered_endings.append(endings[cursor])
        cursor += 1

    var chunks := PackedStringArray()
    chunks.resize(rendered_lines.size())
    for line_index in range(rendered_lines.size()):
        chunks[line_index] = rendered_lines[line_index] + rendered_endings[line_index]
    var rendered_text := "".join(chunks)
    var parsed := _parse_yaml(
        rendered_text,
        file_path if not file_path.is_empty() else "内存YAML"
    )
    if parsed.has("error"):
        return parsed
    if parsed["data"] != data:
        return {"error": "无损写回后的YAML与内存数据不一致, 已阻止保存."}
    return {"text": rendered_text}

func accept_saved(rendered_text: String) -> Error:
    var parsed := _parse_yaml(
        rendered_text,
        file_path if not file_path.is_empty() else "内存YAML"
    )
    if parsed.has("error"):
        return _fail(str(parsed["error"]), ERR_PARSE_ERROR)
    source_text = rendered_text
    original_data = (parsed["data"] as Dictionary).duplicate(true)
    data = original_data.duplicate(true)
    source_fingerprint = rendered_text.sha256_text()
    last_error = ""
    return OK

func collect_entries(root_data: Dictionary) -> Dictionary:
    var root_key := "character" if kind == Kind.CHARACTER else "sprite"
    var raw_entries = root_data.get(root_key)
    if raw_entries is not Array:
        return {"error": "%s根节点缺少%s数组." % [_file_label(), root_key]}
    var entry_by_id: Dictionary = {}
    var ordered_ids: Array[int] = []
    for raw_entry in raw_entries:
        if raw_entry is not Dictionary:
            return {"error": "%s配置条目不是对象." % _entry_label()}
        var entry := raw_entry as Dictionary
        if not entry.has("id") or entry["id"] is not int:
            return {"error": "%s配置条目缺少整数id." % _entry_label()}
        var entry_id := int(entry["id"])
        if entry_by_id.has(entry_id):
            return {"error": "%s配置条目ID重复: %d" % [_entry_label(), entry_id]}
        entry_by_id[entry_id] = entry
        ordered_ids.append(entry_id)
    if entry_by_id.is_empty():
        return {"error": "%s配置中没有条目." % _entry_label()}
    return {
        "entry_by_id": entry_by_id,
        "ordered_ids": ordered_ids,
    }

func get_entry(entry_id: int) -> Dictionary:
    var entries := collect_entries(data)
    if entries.has("error"):
        return {}
    return (entries["entry_by_id"] as Dictionary).get(entry_id, {}) as Dictionary

func get_entry_source(entry_id: int, current_preview := false) -> String:
    var text := source_text
    if current_preview:
        var rendered := render()
        if rendered.has("error"):
            return "# %s\n" % str(rendered["error"])
        text = str(rendered["text"])
    var split_result := _split_lines_preserving_endings(text)
    var lines := split_result["lines"] as Array[String]
    var ranges := _scan_normalized_entry_ranges(lines)
    if ranges.has("error"):
        return "# %s\n" % str(ranges["error"])
    for range_data in ranges["ranges"]:
        if int(range_data["id"]) != entry_id:
            continue
        var block: Array[String] = []
        for index in range(int(range_data["start"]), int(range_data["end"])):
            block.append(lines[index])
        return "\n".join(block).trim_suffix("\n") + "\n"
    return ""

func _render_entry_block(
    block: Array[String],
    block_endings: Array[String],
    original_entry: Dictionary,
    current_entry: Dictionary,
    entry_id: int
) -> Dictionary:
    if original_entry.is_empty() or current_entry.is_empty():
        return {"error": "保存时找不到条目: %d" % entry_id}
    if kind == Kind.CHARACTER:
        var original_mounts = original_entry.get("mounts")
        var current_mounts = current_entry.get("mounts")
        if original_mounts is not Array or current_mounts is not Array \
            or (original_mounts as Array).size() != (current_mounts as Array).size():
            return {"error": "编辑器不允许新增、删除或重排角色骑宠行: %d" % entry_id}
    var mapping_result := _collect_block_mappings(block)
    if mapping_result.has("error"):
        return mapping_result
    var output := block.duplicate()
    var output_endings := block_endings.duplicate()
    var removed_line_indexes: Dictionary = {}
    var id_line_index := -1
    var test_status_line_index := -1
    for mapping in mapping_result["mappings"]:
        var line_index := int(mapping["line_index"])
        var path := mapping["path"] as Array
        var path_key := _path_key(path)
        if path_key == "id":
            id_line_index = line_index
        if path_key == "testStatus":
            test_status_line_index = line_index
        var original_has := _has_path(original_entry, path)
        var current_has := _has_path(current_entry, path)
        if original_has and not current_has:
            if path_key != "testStatus":
                return {
                    "error": "不允许删除已有字段: entry=%d path=%s" % [entry_id, path_key]
                }
            removed_line_indexes[line_index] = true
            continue
        if not original_has or not current_has:
            continue
        var original_value = _get_path(original_entry, path)
        var current_value = _get_path(current_entry, path)
        if original_value == current_value:
            continue
        output[line_index] = _replace_mapping_value(
            block[line_index],
            str(mapping["prefix"]),
            str(mapping["value_code"]),
            current_value,
            path_key
        )
    if id_line_index < 0:
        return {"error": "条目无法定位id行: %d" % entry_id}
    var original_has_status := original_entry.has("testStatus")
    var current_has_status := current_entry.has("testStatus")
    if current_has_status and not original_has_status:
        output.insert(id_line_index + 1, "    testStatus: %d" % int(current_entry["testStatus"]))
        output_endings.insert(
            id_line_index + 1,
            _line_ending_for_insertion(block_endings, id_line_index)
        )
    elif current_has_status and test_status_line_index < 0:
        return {"error": "testStatus字段无法定位: %d" % entry_id}

    var compact: Array[String] = []
    var compact_endings: Array[String] = []
    for line_index in range(output.size()):
        if removed_line_indexes.has(line_index):
            continue
        compact.append(output[line_index])
        compact_endings.append(output_endings[line_index])
    return {"lines": compact, "endings": compact_endings}

func _collect_block_mappings(block: Array[String]) -> Dictionary:
    var mappings: Array[Dictionary] = []
    var parent := ""
    var mount_index := -1
    for line_index in range(block.size()):
        var parsed := _parse_mapping_line(block[line_index])
        if parsed.is_empty():
            continue
        var indent := int(parsed["indent"])
        var key := str(parsed["key"])
        var is_list_item := bool(parsed["is_list_item"])
        var path: Array = []
        if indent == 2 and is_list_item and key == "id":
            path = ["id"]
            parent = ""
        elif indent == 4:
            path = [key]
            parent = key if bool(parsed["is_container"]) else ""
            if parent == "mounts":
                mount_index = -1
        elif kind == Kind.CHARACTER and parent == "sprite" and indent == 6:
            path = ["sprite", key]
        elif kind == Kind.CHARACTER and parent == "mounts" \
            and indent == 6 and is_list_item:
            mount_index += 1
            path = ["mounts", mount_index, key]
        elif kind == Kind.CHARACTER and parent == "mounts" \
            and indent == 8 and mount_index >= 0:
            path = ["mounts", mount_index, key]
        elif kind == Kind.SPRITE and not parent.is_empty() and indent == 6:
            path = [parent, key]
        if path.is_empty() or bool(parsed["is_container"]):
            continue
        parsed["line_index"] = line_index
        parsed["path"] = path
        mappings.append(parsed)
    return {"mappings": mappings}

func _parse_mapping_line(line: String) -> Dictionary:
    var indent := 0
    while indent < line.length() and line[indent] == " ":
        indent += 1
    var trimmed := line.substr(indent)
    if trimmed.is_empty() or trimmed.begins_with("#"):
        return {}
    var is_list_item := trimmed.begins_with("- ")
    var mapping_text := trimmed.trim_prefix("- ") if is_list_item else trimmed
    var colon_index := mapping_text.find(":")
    if colon_index < 0:
        return {}
    var key := mapping_text.substr(0, colon_index).strip_edges()
    if key.is_empty():
        return {}
    var absolute_colon_index := indent + (2 if is_list_item else 0) + colon_index
    var value_segment := line.substr(absolute_colon_index + 1)
    var comment_index := _find_inline_comment(value_segment)
    var value_code := value_segment if comment_index < 0 \
        else value_segment.substr(0, comment_index)
    value_code = value_code.strip_edges()
    return {
        "indent": indent,
        "key": key,
        "is_list_item": is_list_item,
        "is_container": value_code.is_empty(),
        "prefix": line.substr(0, absolute_colon_index + 1),
        "value_code": value_code,
    }

func _replace_mapping_value(
    original_line: String,
    prefix: String,
    original_value_code: String,
    value,
    path_key: String
) -> String:
    var remainder := original_line.substr(prefix.length())
    var comment_index := _find_inline_comment(remainder)
    var comment_suffix := ""
    if comment_index >= 0:
        var suffix_start := comment_index
        while suffix_start > 0 and remainder[suffix_start - 1] in [" ", "\t"]:
            suffix_start -= 1
        comment_suffix = remainder.substr(suffix_start)
    return "%s %s%s" % [
        prefix,
        _serialize_value(value, path_key, original_value_code),
        comment_suffix,
    ]

func _serialize_value(value, path_key: String, original_value_code := "") -> String:
    if value == null:
        return "null"
    if value is bool:
        return "true" if bool(value) else "false"
    if value is int:
        return str(value)
    if value is float:
        return str(value)
    if value is String or value is StringName:
        var string_value := str(value)
        if original_value_code.begins_with("\""):
            return JSON.stringify(string_value)
        if original_value_code.begins_with("'"):
            return "'%s'" % string_value.replace("'", "''")
        if _is_safe_plain_scalar(string_value):
            return string_value
        return JSON.stringify(string_value)
    if value is Array:
        var items: Array[String] = []
        for item in value:
            items.append(_serialize_value(item, path_key))
        return "[%s]" % ",".join(items)
    return JSON.stringify(str(value))

func _is_safe_plain_scalar(value: String) -> bool:
    if value.is_empty() or value != value.strip_edges():
        return false
    if value.to_lower() in ["null", "true", "false", "yes", "no", "on", "off"]:
        return false
    if value[0] in [
        "-", "?", ":", "!", "&", "*", "#", "{", "}", "[", "]", ",", "|", ">", "@", "`", "\"", "'"
    ]:
        return false
    return not value.contains(": ") and not value.contains(" #") \
        and not value.contains("\n")

func _line_ending_for_insertion(endings: Array[String], after_index: int) -> String:
    if after_index >= 0 and after_index < endings.size() \
        and not endings[after_index].is_empty():
        return endings[after_index]
    for index in range(after_index + 1, endings.size()):
        if not endings[index].is_empty():
            return endings[index]
    for index in range(mini(after_index - 1, endings.size() - 1), -1, -1):
        if not endings[index].is_empty():
            return endings[index]
    return "\n"

func _scan_source_entry_ranges(text: String) -> Dictionary:
    return _scan_normalized_entry_ranges(_split_lines_preserving_endings(text)["lines"])

func _scan_normalized_entry_ranges(lines: Array) -> Dictionary:
    var starts: Array[Dictionary] = []
    for line_index in range(lines.size()):
        var line := str(lines[line_index])
        if not line.begins_with("  - id:"):
            continue
        var value := line.substr(line.find(":") + 1)
        var comment_index := _find_inline_comment(value)
        if comment_index >= 0:
            value = value.substr(0, comment_index)
        value = value.strip_edges()
        if not value.is_valid_int():
            return {
                "error": "条目id行非法: line=%d value=%s" % [line_index + 1, value]
            }
        starts.append({"start": line_index, "id": int(value)})
    if starts.is_empty():
        return {"error": "源文本中没有找到条目id行."}
    var ranges: Array[Dictionary] = []
    for index in range(starts.size()):
        ranges.append({
            "start": int(starts[index]["start"]),
            "end": int(starts[index + 1]["start"])
                if index + 1 < starts.size() else lines.size(),
            "id": int(starts[index]["id"]),
        })
    return {"ranges": ranges}

func _split_lines_preserving_endings(text: String) -> Dictionary:
    var lines: Array[String] = []
    var endings: Array[String] = []
    var lf_segments := text.split("\n", true)
    for segment_index in range(lf_segments.size()):
        var segment := str(lf_segments[segment_index])
        var ending := "\n" if segment_index + 1 < lf_segments.size() else ""
        if not ending.is_empty() and segment.ends_with("\r"):
            segment = segment.trim_suffix("\r")
            ending = "\r\n"
        var cr_segments := segment.split("\r", true)
        for cr_index in range(cr_segments.size() - 1):
            lines.append(str(cr_segments[cr_index]))
            endings.append("\r")
        var final_segment := str(cr_segments[-1])
        if not ending.is_empty() or not final_segment.is_empty() or lines.is_empty():
            lines.append(final_segment)
            endings.append(ending)
    return {"lines": lines, "endings": endings}

func _has_path(root: Dictionary, path: Array) -> bool:
    var current = root
    for component in path:
        if current is Dictionary:
            if not (current as Dictionary).has(component):
                return false
            current = (current as Dictionary)[component]
        elif current is Array and component is int:
            var index := int(component)
            if index < 0 or index >= (current as Array).size():
                return false
            current = (current as Array)[index]
        else:
            return false
    return true

func _get_path(root: Dictionary, path: Array):
    var current = root
    for component in path:
        current = (current as Dictionary)[component] \
            if current is Dictionary else (current as Array)[int(component)]
    return current

func _path_key(path: Array) -> String:
    var values: Array[String] = []
    for component in path:
        values.append(str(component))
    return "/".join(values)

func _find_inline_comment(value: String) -> int:
    var quote := ""
    var escaped := false
    for index in range(value.length()):
        var character := value[index]
        if escaped:
            escaped = false
            continue
        if quote == "\"" and character == "\\":
            escaped = true
            continue
        if not quote.is_empty():
            if character == quote:
                quote = ""
            continue
        if character in ["\"", "'"]:
            quote = character
        elif character == "#":
            return index
    return -1

func _parse_yaml(text: String, label: String) -> Dictionary:
    var result = YAML.parse(text)
    if result.has_error():
        return {"error": "YAML解析失败: %s, %s" % [label, result.get_error()]}
    var parsed_data = result.get_data()
    if parsed_data is not Dictionary:
        return {"error": "YAML根节点必须是对象: %s" % label}
    return {"data": parsed_data}

func _file_label() -> String:
    return "character.yaml" if kind == Kind.CHARACTER else "character.sprite.yaml"

func _entry_label() -> String:
    return "角色" if kind == Kind.CHARACTER else "角色精灵"

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
