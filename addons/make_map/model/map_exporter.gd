@tool
class_name MakeMapExporter
extends RefCounted

const FORMAT := "sa-map-server-bundle-v1"

var last_error := ""
var warnings := PackedStringArray()

func export_all(document: MakeMapDocument, catalog: MakeMapResourceCatalog, output_dir: String, build_godot_package := true) -> Error:
    if document == null or not document.is_valid():
        return _fail("没有可导出的地图文档.", ERR_INVALID_DATA)
    warnings.clear()
    var absolute_output := ProjectSettings.globalize_path(output_dir)
    var error := DirAccess.make_dir_recursive_absolute(absolute_output)
    if error != OK:
        return _fail("无法创建导出目录: %s" % output_dir, error)
    var client_dir := output_dir.path_join("client/map")
    var legacy_server_dir := output_dir.path_join("legacy-server/map")
    var new_server_dir := output_dir.path_join("server/maps/%d" % document.map_id)
    for directory in [client_dir, legacy_server_dir, new_server_dir]:
        error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
        if error != OK:
            return _fail("无法创建导出子目录: %s" % directory, error)

    error = document.write_client_dat(client_dir.path_join("%d.dat" % document.map_id))
    if error != OK:
        return _fail(document.last_error, error)
    error = _write_legacy_server_map(document, legacy_server_dir.path_join(str(document.map_id)))
    if error != OK:
        return error
    error = document.write_client_dat(new_server_dir.path_join("map.dat"))
    if error != OK:
        return _fail(document.last_error, error)

    var walkable := _build_walkable(document, catalog)
    var walkable_file := FileAccess.open(new_server_dir.path_join("walkable.bin"), FileAccess.WRITE)
    if walkable_file == null:
        return _fail("无法写入新服务端 walkable.bin.", FileAccess.get_open_error())
    walkable_file.store_buffer(walkable)
    walkable_file.close()
    error = _write_json(new_server_dir.path_join("entities.json"), document.entities)
    if error != OK:
        return error
    error = _write_json(new_server_dir.path_join("manifest.json"), {
        "format": FORMAT,
        "map_id": document.map_id,
        "display_name": document.display_name,
        "width": document.width,
        "height": document.height,
        "map_data": "map.dat",
        "walkable_data": "walkable.bin",
        "entities": "entities.json",
    })
    if error != OK:
        return error
    error = _write_mapwarp_fragment(document, output_dir.path_join("legacy-server/mapwarp.fragment.txt"))
    if error != OK:
        return error
    error = _write_npc_fragment(document, output_dir.path_join("legacy-server/%dnpc_m.create" % document.map_id))
    if error != OK:
        return error
    error = _write_json(output_dir.path_join("export-report.json"), {
        "map_id": document.map_id,
        "client_map": "client/map/%d.dat" % document.map_id,
        "legacy_server_map": "legacy-server/map/%d" % document.map_id,
        "new_server_bundle": "server/maps/%d" % document.map_id,
        "warnings": Array(warnings),
    })
    if error != OK:
        return error
    if build_godot_package:
        error = _compile_godot_package(document, catalog, output_dir, client_dir.path_join("%d.dat" % document.map_id))
        if error != OK:
            return error
    last_error = ""
    return OK

func _compile_godot_package(document: MakeMapDocument, catalog: MakeMapResourceCatalog, output_dir: String, client_map_path: String) -> Error:
    if catalog == null or catalog.profile == null:
        return _fail("生成 Godot 地图包需要有效的资源配置.", ERR_INVALID_DATA)
    var package_parent := output_dir.path_join("godot/assets/map")
    var package_dir := package_parent.path_join(str(document.map_id))
    if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(package_dir)):
        return _fail("Godot 地图包目录已存在, 为避免覆盖请改用空导出目录: %s" % package_dir, ERR_ALREADY_EXISTS)
    var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(package_parent))
    if error != OK:
        return _fail("无法创建 Godot 地图包父目录: %s" % package_parent, error)

    var compiler_path := ProjectSettings.globalize_path("res://tools/map/compile_sa_map.py")
    var profile := catalog.profile
    var arguments := PackedStringArray([
        compiler_path,
        "--map-file", ProjectSettings.globalize_path(client_map_path),
        "--map-id", str(document.map_id),
        "--display-name", document.display_name,
        "--adrn", ProjectSettings.globalize_path(profile.adrn_path),
        "--offsets", ProjectSettings.globalize_path(profile.offset_path),
        "--resource-root", ProjectSettings.globalize_path(profile.ground_resource_root),
        "--mapset", ProjectSettings.globalize_path(profile.mapset_path),
        "--mapwarp", ProjectSettings.globalize_path(profile.mapwarp_path),
        "--output", ProjectSettings.globalize_path(package_dir),
    ])
    var compiler_output: Array = []
    var exit_code := OS.execute("python", arguments, compiler_output, true)
    if exit_code != 0:
        return _fail("Godot 地图包编译失败(exit=%d):\n%s" % [exit_code, "\n".join(compiler_output)], FAILED)

    var walkable_file := FileAccess.open(package_dir.path_join("walkable.bin"), FileAccess.WRITE)
    if walkable_file == null:
        return _fail("无法写入 Godot 地图包的 walkable.bin.", FileAccess.get_open_error())
    walkable_file.store_buffer(_build_walkable(document, catalog))
    walkable_file.close()
    error = _patch_godot_manifest(document, package_dir.path_join("manifest.json"))
    if error != OK:
        return error
    return OK

func _patch_godot_manifest(document: MakeMapDocument, path: String) -> Error:
    var input := FileAccess.open(path, FileAccess.READ)
    if input == null:
        return _fail("无法读取 Godot 地图包清单: %s" % path, FileAccess.get_open_error())
    var parsed = JSON.parse_string(input.get_as_text())
    input.close()
    if parsed is not Dictionary:
        return _fail("Godot 地图包清单不是有效 JSON 对象: %s" % path, ERR_PARSE_ERROR)
    var outgoing: Array = []
    var connected := {}
    for raw_warp in document.get_entities(&"warps"):
        if raw_warp is not Dictionary:
            continue
        var warp := raw_warp as Dictionary
        var target_map_id := int(warp.get("target_map_id", 0))
        outgoing.append({
            "line": int(warp.get("source_line", 0)),
            "command": str(warp.get("command", "NONE")),
            "condition": str(warp.get("condition", "NULL")),
            "source": {"map_id": document.map_id, "x": int(warp.get("x", 0)), "y": int(warp.get("y", 0))},
            "target": {"map_id": target_map_id, "x": int(warp.get("target_x", 0)), "y": int(warp.get("target_y", 0))},
            "extra": str(warp.get("extra", "NULL")),
        })
        if target_map_id > 0:
            connected[target_map_id] = true
    var connected_ids: Array = connected.keys()
    connected_ids.sort()
    parsed["warps"] = {"outgoing": outgoing, "incoming": []}
    parsed["connected_map_ids"] = connected_ids
    return _write_json(path, parsed as Dictionary)

func _write_legacy_server_map(document: MakeMapDocument, path: String) -> Error:
    if document.map_id <= 0 or document.map_id > MakeMapDocument.MAX_UINT16 \
        or document.width <= 0 or document.width > MakeMapDocument.MAX_UINT16 \
        or document.height <= 0 or document.height > MakeMapDocument.MAX_UINT16:
        return _fail("LS2MAP 的地图 ID、宽度和高度必须在 1..65535 之间.", ERR_INVALID_DATA)
    var output := FileAccess.open(path, FileAccess.WRITE)
    if output == null:
        return _fail("无法写入旧服务端地图: %s" % path, FileAccess.get_open_error())
    output.store_buffer("LS2MAP".to_ascii_buffer())
    output.big_endian = true
    output.store_16(document.map_id)
    var name_bytes := PackedByteArray()
    name_bytes.resize(32)
    name_bytes.fill(0)
    var source_name := document.legacy_name_bytes
    if source_name.is_empty():
        source_name = document.display_name.to_utf8_buffer()
        if _contains_non_ascii(document.display_name):
            warnings.append("旧服务端名称字段要求原服编码. 当前没有原地图名称字节, 已写入 UTF-8; 中文名称可能乱码.")
    for byte_index in range(mini(32, source_name.size())):
        name_bytes[byte_index] = source_name[byte_index]
    output.store_buffer(name_bytes)
    output.store_16(document.width)
    output.store_16(document.height)
    for value in document.ground_layer:
        output.store_16(value)
    for value in document.object_layer:
        output.store_16(value)
    output.close()
    if _has_walkability_overrides(document):
        warnings.append("旧 LS2MAP 不保存独立通行覆盖层; 旧服务端仍会按 mapset.txt 的地面/物件规则计算碰撞.")
    return OK

func _build_walkable(document: MakeMapDocument, catalog: MakeMapResourceCatalog) -> PackedByteArray:
    var result := PackedByteArray()
    result.resize(document.width * document.height)
    for cell_index in range(result.size()):
        var override := int(document.walkability_overrides[cell_index])
        if override != MakeMapDocument.WALKABILITY_INHERIT:
            result[cell_index] = override
        elif catalog != null:
            result[cell_index] = catalog.get_original_walkability(
                document.ground_layer[cell_index],
                document.object_layer[cell_index]
            )
        else:
            result[cell_index] = MakeMapDocument.WALKABILITY_BLOCKED
    return result

func _write_mapwarp_fragment(document: MakeMapDocument, path: String) -> Error:
    var output := FileAccess.open(path, FileAccess.WRITE)
    if output == null:
        return _fail("无法写入 mapwarp 片段: %s" % path, FileAccess.get_open_error())
    output.store_line("# map %d %s" % [document.map_id, document.display_name])
    for raw_warp in document.get_entities(&"warps"):
        if raw_warp is not Dictionary:
            continue
        var warp := raw_warp as Dictionary
        output.store_line("%s:%s:%d,%d,%d:%d,%d,%d:%s" % [
            str(warp.get("command", "NONE")),
            str(warp.get("condition", "NULL")),
            document.map_id,
            int(warp.get("x", 0)),
            int(warp.get("y", 0)),
            int(warp.get("target_map_id", 0)),
            int(warp.get("target_x", 0)),
            int(warp.get("target_y", 0)),
            str(warp.get("extra", "NULL")),
        ])
    output.close()
    return OK

func _write_npc_fragment(document: MakeMapDocument, path: String) -> Error:
    var utf8_path := path + ".utf8.tmp"
    var output := FileAccess.open(utf8_path, FileAccess.WRITE)
    if output == null:
        return _fail("无法写入 NPCCREATE UTF-8 临时片段: %s" % utf8_path, FileAccess.get_open_error())
    output.store_line("NPCCREATE")
    output.store_line("# generated by make.map")
    for raw_npc in document.get_entities(&"npcs"):
        if raw_npc is not Dictionary:
            continue
        var npc := raw_npc as Dictionary
        var properties = npc.get("properties", {})
        if properties is Dictionary and not properties.is_empty():
            var copied := (properties as Dictionary).duplicate(true)
            copied["floorid"] = str(document.map_id)
            var npc_x := int(npc.get("x", 0))
            var npc_y := int(npc.get("y", 0))
            if copied.has("borncenter"):
                copied["borncenter"] = "%d,%d" % [npc_x, npc_y]
            if copied.has("borncorner") or not copied.has("borncenter"):
                copied["borncorner"] = "%d,%d,%d,%d" % [npc_x, npc_y, npc_x, npc_y]
            copied["graphicname"] = int(npc.get("graphic_name", copied.get("graphicname", 0)))
            copied["name"] = str(npc.get("name", copied.get("name", "NPC")))
            copied["dir"] = int(npc.get("direction", copied.get("dir", 0)))
            copied["enemy"] = str(npc.get("enemy", copied.get("enemy", "")))
            _write_npc_properties(output, copied)
        else:
            _write_npc_properties(output, {
                "floorid": document.map_id,
                "borncorner": "%d,%d,%d,%d" % [
                    int(npc.get("x", 0)), int(npc.get("y", 0)),
                    int(npc.get("x", 0)), int(npc.get("y", 0)),
                ],
                "time": 0,
                "createnum": 1,
                "graphicname": int(npc.get("graphic_name", 0)),
                "name": str(npc.get("name", "NPC")),
                "dir": int(npc.get("direction", 0)),
                "enemy": str(npc.get("enemy", "")),
            })
    output.close()
    var process_output: Array = []
    var arguments := PackedStringArray([
        ProjectSettings.globalize_path("res://tools/map/convert_legacy_text_encoding.py"),
        "--input", ProjectSettings.globalize_path(utf8_path),
        "--output", ProjectSettings.globalize_path(path),
        "--source", "utf-8",
        "--target", "gb18030",
    ])
    var exit_code := OS.execute("python", arguments, process_output, true)
    DirAccess.remove_absolute(ProjectSettings.globalize_path(utf8_path))
    if exit_code != 0:
        return _fail("NPCCREATE 转换为 GB18030 失败(exit=%d):\n%s" % [exit_code, "\n".join(process_output)], FAILED)
    return OK

func _write_npc_properties(output: FileAccess, properties: Dictionary) -> void:
    output.store_line("{")
    var preferred_order := ["floorid", "borncenter", "borncorner", "movecenter", "movecorner", "time", "createnum", "graphicname", "name", "dir", "ignoreinvincible", "enemy"]
    var written := {}
    for key in preferred_order:
        if properties.has(key):
            output.store_line("%s=%s" % [key, properties[key]])
            written[key] = true
    var remaining: Array = properties.keys()
    remaining.sort()
    for key in remaining:
        if not written.has(key):
            output.store_line("%s=%s" % [key, properties[key]])
    output.store_line("}")
    output.store_line("")

func _has_walkability_overrides(document: MakeMapDocument) -> bool:
    for value in document.walkability_overrides:
        if value != MakeMapDocument.WALKABILITY_INHERIT:
            return true
    return false

func _contains_non_ascii(value: String) -> bool:
    for byte in value.to_utf8_buffer():
        if byte > 0x7f:
            return true
    return false

func _write_json(path: String, data: Dictionary) -> Error:
    var output := FileAccess.open(path, FileAccess.WRITE)
    if output == null:
        return _fail("无法写入 JSON 文件: %s" % path, FileAccess.get_open_error())
    output.store_string(JSON.stringify(data, "  ", false) + "\n")
    output.close()
    return OK

func _fail(message: String, error: Error) -> Error:
    last_error = message
    return error
