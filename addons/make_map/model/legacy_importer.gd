@tool
class_name MakeMapLegacyImporter
extends RefCounted

var last_error := ""

func import_bundle(map_id: int, width: int, height: int, mapwarp_path: String, npc_path: String, server_map_path: String) -> Dictionary:
    var temporary_dir := ProjectSettings.globalize_path("user://make_map")
    var error := DirAccess.make_dir_recursive_absolute(temporary_dir)
    if error != OK:
        last_error = "无法创建原服导入临时目录: %s" % temporary_dir
        return {}
    var output_path := temporary_dir.path_join("legacy-import-%d-%d.json" % [map_id, Time.get_ticks_msec()])
    var arguments := PackedStringArray([
        ProjectSettings.globalize_path("res://tools/map/import_legacy_map_entities.py"),
        "--map-id", str(map_id),
        "--width", str(width),
        "--height", str(height),
        "--output", output_path,
    ])
    if not mapwarp_path.is_empty():
        arguments.append_array(PackedStringArray(["--mapwarp", ProjectSettings.globalize_path(mapwarp_path)]))
    if not npc_path.is_empty():
        arguments.append_array(PackedStringArray(["--npc-file", ProjectSettings.globalize_path(npc_path)]))
    if not server_map_path.is_empty():
        arguments.append_array(PackedStringArray(["--server-map", ProjectSettings.globalize_path(server_map_path)]))
    var process_output: Array = []
    var exit_code := OS.execute("python", arguments, process_output, true)
    if exit_code != 0:
        if FileAccess.file_exists(output_path):
            DirAccess.remove_absolute(output_path)
        last_error = "原服实体导入失败(exit=%d):\n%s" % [exit_code, "\n".join(process_output)]
        return {}
    var input := FileAccess.open(output_path, FileAccess.READ)
    if input == null:
        last_error = "原服实体导入没有生成结果: %s" % output_path
        return {}
    var parsed = JSON.parse_string(input.get_as_text())
    input.close()
    DirAccess.remove_absolute(output_path)
    if parsed is not Dictionary or str(parsed.get("format", "")) != "sa-map-legacy-import-v1":
        last_error = "原服实体导入结果格式非法."
        return {}
    last_error = ""
    return parsed as Dictionary
