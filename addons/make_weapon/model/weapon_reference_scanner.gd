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

var last_error := ""

# 引用检查只覆盖客户端和服务端实际配置目录, 结果按两端分组, 便于分别复制和核对.
func scan(id: int, maximum_results_per_side := 100) -> Dictionary:
    var regex := RegEx.new()
    var compile_error := regex.compile("(?<![0-9])%d(?![0-9])" % id)
    if compile_error != OK:
        last_error = "武器ID引用扫描正则编译失败."
        return {"client": [], "server": []}
    var results := {
        "client": [] as Array[Dictionary],
        "server": [] as Array[Dictionary],
    }
    var roots := {
        "client": ProjectSettings.globalize_path("res://config"),
        "server": ProjectSettings.globalize_path("res://../server/config"),
    }
    for side in ["client", "server"]:
        _scan_directory(
            str(roots[side]),
            regex,
            results[side] as Array[Dictionary],
            maximum_results_per_side
        )
    last_error = ""
    return results

func _scan_directory(
    path: String,
    regex: RegEx,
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
            _scan_directory(child, regex, results, maximum_results)
        elif _is_text_file(name):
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
