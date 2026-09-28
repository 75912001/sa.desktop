extends SceneTree

const CatalogSet := preload("res://addons/make_weapon/model/weapon_catalog_set.gd")
const AssetCatalog := preload("res://addons/make_weapon/model/weapon_asset_catalog.gd")
const Validator := preload("res://addons/make_weapon/model/weapon_validator.gd")
const RuntimeRenderer := preload("res://addons/make_weapon/model/weapon_runtime_renderer.gd")
const Storage := preload("res://addons/make_weapon/model/weapon_storage.gd")
const SYNTHESIS_ORIGINAL_INDEX := "res://config.raw/item.synthesis.original.yaml"

var synthesis_selection: Dictionary = {}

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var options := _parse_options(OS.get_cmdline_user_args())
    if options.has("error"):
        _finish_error(str(options["error"]))
        return
    var catalog := CatalogSet.new()
    var source_paths := MakeWeaponSchema.catalog_paths()
    if options.has("catalog_directory"):
        source_paths = _paths_in_directory(str(options["catalog_directory"]))
    var load_error := catalog.load_files(source_paths)
    if load_error != OK:
        _finish_error(catalog.last_error)
        return
    var assets := AssetCatalog.new()
    var asset_error := assets.load_weapon_assets()
    if asset_error != OK:
        _finish_error(assets.last_error)
        return
    var validator := Validator.new()
    if str(options["mode"]) in ["check_synthesis_outputs", "publish_synthesis_outputs"]:
        var selection_error: Error = _select_synthesis_outputs(catalog, validator, assets)
        if selection_error != OK:
            return
    var validation_errors := validator.validate_catalog_for_export(catalog, assets)
    if not validation_errors.is_empty():
        _finish_error("武器目录校验失败:\n%s" % "\n".join(validation_errors))
        return

    var renderer := RuntimeRenderer.new()
    var server_texts := PackedStringArray()
    var client_texts := PackedStringArray()
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        for target in [RuntimeRenderer.TARGET_SERVER, RuntimeRenderer.TARGET_CLIENT]:
            var rendered := renderer.render(catalog.get_document(weapon_type), target)
            if rendered.has("error"):
                _finish_error(str(rendered["error"]))
                return
            if target == RuntimeRenderer.TARGET_SERVER:
                server_texts.append(str(rendered["text"]))
            else:
                client_texts.append(str(rendered["text"]))
    if str(options["mode"]) in ["export", "publish_synthesis_outputs"]:
        var storage := Storage.new()
        if str(options["mode"]) == "publish_synthesis_outputs":
            var save_error := storage.save_catalog(catalog, validator, assets)
            if save_error != OK:
                _finish_error(storage.last_error)
                return
        var export_error := storage.export_runtime(
            catalog,
            validator,
            assets,
            renderer,
            str(options.get("server_output_directory", "")),
            str(options.get("client_output_directory", ""))
        )
        if export_error != OK:
            _finish_error(storage.last_error)
            return
        _finish_success(
            catalog,
            str(options["mode"]),
            storage.last_output_sha256,
            storage.last_client_output_sha256
        )
        return
    _finish_success(
        catalog,
        str(options["mode"]),
        "".join(server_texts).sha256_text(),
        "".join(client_texts).sha256_text()
    )

func _parse_options(arguments: PackedStringArray) -> Dictionary:
    var result := {
        "mode": "check",
        "catalog_directory": "",
        "server_output_directory": "",
        "client_output_directory": "",
    }
    for argument in arguments:
        if argument == "--check":
            result["mode"] = "check"
        elif argument == "--export":
            result["mode"] = "export"
        elif argument == "--check-synthesis-outputs":
            result["mode"] = "check_synthesis_outputs"
        elif argument == "--publish-synthesis-outputs":
            result["mode"] = "publish_synthesis_outputs"
        elif argument.begins_with("--catalog-dir="):
            result["catalog_directory"] = argument.trim_prefix("--catalog-dir=")
        elif argument.begins_with("--server-output-dir="):
            result["server_output_directory"] = argument.trim_prefix("--server-output-dir=")
        elif argument.begins_with("--client-output-dir="):
            result["client_output_directory"] = argument.trim_prefix("--client-output-dir=")
        else:
            return {"error": "未知参数: %s" % argument}
    for key in ["catalog_directory", "server_output_directory", "client_output_directory"]:
        if str(result[key]).is_empty():
            result.erase(key)
    return result

func _paths_in_directory(directory: String) -> Dictionary:
    var paths: Dictionary = {}
    var absolute_directory := ProjectSettings.globalize_path(directory)
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        paths[weapon_type] = absolute_directory.path_join(MakeWeaponSchema.catalog_path(weapon_type).get_file())
    return paths

func _select_synthesis_outputs(catalog, validator, assets) -> Error:
    var output_original_ids_result := _load_synthesis_output_original_ids()
    if output_original_ids_result.has("error"):
        _finish_error(str(output_original_ids_result["error"]))
        return ERR_INVALID_DATA
    var output_original_ids := output_original_ids_result["ids"] as Dictionary
    var matched := 0
    var changed := 0
    var blockers: Array[String] = []
    var matched_by_type: Dictionary = {}
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        matched_by_type[weapon_type] = 0
    for raw_record in catalog.get_records():
        var record := raw_record as Dictionary
        var original_id = record.get("originalId")
        if original_id is not int or not output_original_ids.has(int(original_id)):
            continue
        matched += 1
        var weapon_type := str(record["weaponType"])
        matched_by_type[weapon_type] = int(matched_by_type[weapon_type]) + 1
        for blocker in validator.get_publish_blockers(record, assets):
            blockers.append("%s: %s" % [catalog.get_record_identity(record), blocker])
        if str(record.get("status", "")) == "published":
            continue
        # 批量状态切换不逐条重扫整份目录; 下方统一执行完整发布校验和保存前结构校验.
        record["status"] = "published"
        changed += 1
    if matched == 0:
        _finish_error("原版合成索引没有匹配到武器产物.")
        return ERR_DOES_NOT_EXIST
    if not blockers.is_empty():
        _finish_error("原版合成武器产物存在发布阻止项:\n%s" % "\n".join(blockers))
        return ERR_INVALID_DATA
    synthesis_selection = {
        "source": SYNTHESIS_ORIGINAL_INDEX,
        "matched": matched,
        "changed": changed,
        "groups": matched_by_type,
    }
    return OK

func _load_synthesis_output_original_ids() -> Dictionary:
    var input := FileAccess.open(SYNTHESIS_ORIGINAL_INDEX, FileAccess.READ)
    if input == null:
        return {"error": "无法读取原版合成索引: %s" % SYNTHESIS_ORIGINAL_INDEX}
    var ids: Dictionary = {}
    var in_items := false
    var line_number := 0
    while not input.eof_reached():
        var line := input.get_line()
        line_number += 1
        if line == "items:":
            in_items = true
            continue
        if not in_items or not line.begins_with("  - "):
            continue
        var entry = JSON.parse_string(line.substr(4))
        if entry is not Dictionary:
            return {"error": "原版合成索引记录解析失败: %s:%d" % [SYNTHESIS_ORIGINAL_INDEX, line_number]}
        if bool((entry as Dictionary).get("canMergeTo", false)):
            ids[int((entry as Dictionary)["originalId"])] = true
    if ids.is_empty():
        return {"error": "原版合成索引没有可作为产物的记录: %s" % SYNTHESIS_ORIGINAL_INDEX}
    return {"ids": ids}

func _finish_success(
    catalog,
    mode: String,
    output_sha256: String,
    client_output_sha256: String
) -> void:
    var groups: Dictionary = {}
    for weapon_type in MakeWeaponSchema.WEAPON_TYPE_ORDER:
        groups[weapon_type] = {"total": 0, "published": 0, "draft": 0}
    for raw_record in catalog.get_records():
        var record := raw_record as Dictionary
        var group := groups[str(record["weaponType"])] as Dictionary
        group["total"] = int(group["total"]) + 1
        var status := str(record["status"])
        group[status] = int(group[status]) + 1
    var result := {
        "ok": true,
        "mode": mode,
        "catalog": catalog.file_path,
        "records": catalog.get_records().size(),
        "published": catalog.get_count_by_status("published"),
        "draft": catalog.get_count_by_status("draft"),
        "outputSha256": output_sha256,
        "clientOutputSha256": client_output_sha256,
        "groups": groups,
    }
    if not synthesis_selection.is_empty():
        result["synthesisSelection"] = synthesis_selection
    print(JSON.stringify(result, "  "))
    quit(0)

func _finish_error(message: String) -> void:
    printerr(JSON.stringify({"ok": false, "error": message}, "  "))
    quit(1)
