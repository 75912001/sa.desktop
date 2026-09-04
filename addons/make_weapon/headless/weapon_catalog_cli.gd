extends SceneTree

const CatalogDocument := preload("res://addons/make_weapon/model/weapon_catalog_document.gd")
const AssetCatalog := preload("res://addons/make_weapon/model/weapon_asset_catalog.gd")
const Validator := preload("res://addons/make_weapon/model/weapon_validator.gd")
const RuntimeRenderer := preload("res://addons/make_weapon/model/weapon_runtime_renderer.gd")
const Storage := preload("res://addons/make_weapon/model/weapon_storage.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var options := _parse_options(OS.get_cmdline_user_args())
    if options.has("error"):
        _finish_error(str(options["error"]))
        return
    var catalog_path := str(options.get(
        "catalog",
        ProjectSettings.globalize_path(MakeWeaponSchema.DEFAULT_CATALOG_PATH)
    ))
    var catalog := CatalogDocument.new()
    var load_error := catalog.load_file(catalog_path)
    if load_error != OK:
        _finish_error(catalog.last_error)
        return
    var assets := AssetCatalog.new()
    var asset_error := assets.load_weapon_assets()
    if asset_error != OK:
        _finish_error(assets.last_error)
        return
    var validator := Validator.new()
    var validation_errors := validator.validate_catalog_for_export(catalog, assets)
    if not validation_errors.is_empty():
        _finish_error("武器目录校验失败:\n%s" % "\n".join(validation_errors))
        return

    var renderer := RuntimeRenderer.new()
    var rendered := renderer.render(catalog)
    if rendered.has("error"):
        _finish_error(str(rendered["error"]))
        return
    if str(options["mode"]) == "export":
        var storage := Storage.new()
        var export_error := storage.export_runtime(
            catalog,
            validator,
            assets,
            renderer,
            str(options.get("output", ""))
        )
        if export_error != OK:
            _finish_error(storage.last_error)
            return
        _finish_success(catalog, str(options["mode"]), storage.last_output_sha256)
        return
    _finish_success(catalog, str(options["mode"]), str(rendered["text"]).sha256_text())

func _parse_options(arguments: PackedStringArray) -> Dictionary:
    var result := {"mode": "check", "catalog": "", "output": ""}
    for argument in arguments:
        if argument == "--check":
            result["mode"] = "check"
        elif argument == "--export":
            result["mode"] = "export"
        elif argument.begins_with("--catalog="):
            result["catalog"] = argument.trim_prefix("--catalog=")
        elif argument.begins_with("--output="):
            result["output"] = argument.trim_prefix("--output=")
        else:
            return {"error": "未知参数: %s" % argument}
    if str(result["catalog"]).is_empty():
        result.erase("catalog")
    if str(result["output"]).is_empty():
        result.erase("output")
    return result

func _finish_success(
    catalog: MakeWeaponCatalogDocument,
    mode: String,
    output_sha256: String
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
        "groups": groups,
    }
    print(JSON.stringify(result, "  "))
    quit(0)

func _finish_error(message: String) -> void:
    printerr(JSON.stringify({"ok": false, "error": message}, "  "))
    quit(1)
