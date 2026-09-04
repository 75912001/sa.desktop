@tool
class_name MakeWeaponReferenceScanner
extends RefCounted

const TEXT_EXTENSIONS := [
    "cfg",
    "gd",
    "go",
    "json",
    "md",
    "proto",
    "py",
    "sh",
    "toml",
    "tres",
    "tscn",
    "yaml",
    "yml",
]

const EXCLUDED_DIRECTORIES := [
    ".git",
    ".godot",
    ".codex-tmp",
    ".codex_tmp",
    "assets",
    "map",
    "outputs",
]

var last_error := ""

# 只在用户确认修改已发布 modernId 前执行. 扫描排除武器目录和服务端生成文件本身,
# 但保留 sa.desktop/config/item.weapon.yaml, 以提醒用户显式同步客户端副本.
func scan(modern_id: int, maximum_results := 100) -> Array[Dictionary]:
    var regex := RegEx.new()
    var compile_error := regex.compile("(?<![0-9])%d(?![0-9])" % modern_id)
    if compile_error != OK:
        last_error = "武器ID引用扫描正则编译失败."
        return []
    var results: Array[Dictionary] = []
    var roots := [
        ProjectSettings.globalize_path("res://../server"),
        ProjectSettings.globalize_path("res://"),
    ]
    var excluded_files := {
        ProjectSettings.globalize_path(MakeWeaponSchema.DEFAULT_CATALOG_PATH).replace("\\", "/"): true,
        ProjectSettings.globalize_path(MakeWeaponSchema.DEFAULT_RUNTIME_PATH).replace("\\", "/"): true,
    }
    for root in roots:
        _scan_directory(str(root), regex, excluded_files, results, maximum_results)
        if results.size() >= maximum_results:
            break
    last_error = ""
    return results

func _scan_directory(
    path: String,
    regex: RegEx,
    excluded_files: Dictionary,
    results: Array[Dictionary],
    maximum_results: int
) -> void:
    if results.size() >= maximum_results:
        return
    var directory := DirAccess.open(path)
    if directory == null:
        return
    directory.list_dir_begin()
    var name := directory.get_next()
    while not name.is_empty() and results.size() < maximum_results:
        if name in [".", ".."]:
            name = directory.get_next()
            continue
        var child := path.path_join(name)
        if directory.current_is_dir():
            if name not in EXCLUDED_DIRECTORIES:
                _scan_directory(child, regex, excluded_files, results, maximum_results)
        elif _is_text_file(name):
            var normalized := child.replace("\\", "/")
            if not excluded_files.has(normalized):
                _scan_file(child, regex, results, maximum_results)
        name = directory.get_next()
    directory.list_dir_end()

func _scan_file(
    path: String,
    regex: RegEx,
    results: Array[Dictionary],
    maximum_results: int
) -> void:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return
    var line_number := 0
    while not file.eof_reached() and results.size() < maximum_results:
        var line := file.get_line()
        line_number += 1
        if regex.search(line) != null:
            results.append({
                "path": path,
                "line": line_number,
                "text": line.strip_edges().left(240),
            })
    file.close()

func _is_text_file(file_name: String) -> bool:
    return file_name.get_extension().to_lower() in TEXT_EXTENSIONS
