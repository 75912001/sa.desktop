from __future__ import annotations

import argparse
import json
import struct
from pathlib import Path


def read_legacy_text(path: Path) -> str:
    data = path.read_bytes()
    for encoding in ("utf-8-sig", "gb18030", "big5"):
        try:
            return data.decode(encoding)
        except UnicodeDecodeError:
            continue
    raise UnicodeError(f"无法识别原服文本编码: {path}")


def parse_map_coordinate(value: str) -> dict[str, int] | None:
    fields = value.split(",")
    if len(fields) != 3:
        return None
    try:
        map_id, x, y = (int(field.strip()) for field in fields)
    except ValueError:
        return None
    return {"map_id": map_id, "x": x, "y": y}


def parse_warps(path: Path | None, map_id: int, width: int, height: int) -> list[dict[str, object]]:
    if path is None:
        return []
    result: list[dict[str, object]] = []
    for line_number, raw_line in enumerate(read_legacy_text(path).splitlines(), start=1):
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        fields = line.split(":")
        if len(fields) != 5:
            continue
        source = parse_map_coordinate(fields[2])
        target = parse_map_coordinate(fields[3])
        if source is None or target is None or source["map_id"] != map_id:
            continue
        if not 0 <= source["x"] < width or not 0 <= source["y"] < height:
            continue
        result.append(
            {
                "id": len(result) + 1,
                "name": f"传送 {line_number} -> {target['map_id']}",
                "x": source["x"],
                "y": source["y"],
                "command": fields[0],
                "condition": fields[1],
                "target_map_id": target["map_id"],
                "target_x": target["x"],
                "target_y": target["y"],
                "extra": fields[4],
                "source_line": line_number,
            }
        )
    return result


def parse_npc_coordinate(value: str) -> tuple[int, int] | None:
    fields = value.split(",")
    if len(fields) < 2:
        return None
    try:
        return int(fields[0].strip()), int(fields[1].strip())
    except ValueError:
        return None


def npc_from_properties(
    properties: dict[str, str],
    source_path: Path,
    source_line: int,
    map_id: int,
    width: int,
    height: int,
) -> dict[str, object] | None:
    try:
        floor_id = int(properties.get("floorid", "-1"))
    except ValueError:
        return None
    if floor_id != map_id:
        return None
    coordinate = parse_npc_coordinate(
        properties.get("borncenter", properties.get("borncorner", ""))
    )
    if coordinate is None or not 0 <= coordinate[0] < width or not 0 <= coordinate[1] < height:
        return None

    def integer_property(name: str) -> int:
        try:
            return int(properties.get(name, "0"))
        except ValueError:
            return 0

    return {
        "name": properties.get("name", "NPC"),
        "x": coordinate[0],
        "y": coordinate[1],
        "graphic_name": integer_property("graphicname"),
        "direction": integer_property("dir"),
        "enemy": properties.get("enemy", ""),
        "source_file": str(source_path),
        "source_line": source_line,
        "properties": properties.copy(),
    }


def parse_npcs(path: Path | None, map_id: int, width: int, height: int) -> list[dict[str, object]]:
    if path is None:
        return []
    result: list[dict[str, object]] = []
    properties: dict[str, str] = {}
    source_line = 0
    in_block = False
    for raw_line in read_legacy_text(path).splitlines():
        line = raw_line.strip()
        if line.startswith("#line "):
            try:
                source_line = int(line.removeprefix("#line ").strip())
            except ValueError:
                source_line = 0
            continue
        if line == "{":
            in_block = True
            properties = {}
            continue
        if line == "}":
            if in_block:
                entity = npc_from_properties(
                    properties, path, source_line, map_id, width, height
                )
                if entity is not None:
                    entity["id"] = len(result) + 1
                    result.append(entity)
            in_block = False
            properties = {}
            continue
        if not in_block or not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", maxsplit=1)
        properties[key.strip()] = value.strip()
    return result


def read_legacy_map_header(
    path: Path | None, map_id: int, width: int, height: int
) -> tuple[list[int], str]:
    if path is None:
        return [], ""
    data = path.read_bytes()
    if len(data) < 44 or data[:6] != b"LS2MAP":
        raise ValueError(f"旧服务端地图头非法: {path}")
    loaded_map_id = struct.unpack_from(">H", data, 6)[0]
    loaded_width, loaded_height = struct.unpack_from(">HH", data, 40)
    if (loaded_map_id, loaded_width, loaded_height) != (map_id, width, height):
        raise ValueError(
            f"旧服务端地图头与客户端地图不一致: "
            f"server={(loaded_map_id, loaded_width, loaded_height)}, "
            f"client={(map_id, width, height)}, path={path}"
        )
    raw_name = data[8:40]
    display_name = raw_name.split(b"\0", maxsplit=1)[0].decode("gb18030", errors="replace")
    return list(raw_name), display_name


def main() -> None:
    parser = argparse.ArgumentParser(description="把原服地图实体和 GBK 文本转换为 UTF-8 JSON.")
    parser.add_argument("--map-id", type=int, required=True)
    parser.add_argument("--width", type=int, required=True)
    parser.add_argument("--height", type=int, required=True)
    parser.add_argument("--mapwarp")
    parser.add_argument("--npc-file")
    parser.add_argument("--server-map")
    parser.add_argument("--output", required=True)
    args = parser.parse_args()

    mapwarp = Path(args.mapwarp).resolve() if args.mapwarp else None
    npc_file = Path(args.npc_file).resolve() if args.npc_file else None
    server_map = Path(args.server_map).resolve() if args.server_map else None
    legacy_name_bytes, legacy_display_name = read_legacy_map_header(
        server_map, args.map_id, args.width, args.height
    )
    result = {
        "format": "sa-map-legacy-import-v1",
        "entities": {
            "warps": parse_warps(mapwarp, args.map_id, args.width, args.height),
            "npcs": parse_npcs(npc_file, args.map_id, args.width, args.height),
            "interactives": [],
        },
        "legacy_name_bytes": legacy_name_bytes,
        "legacy_display_name": legacy_display_name,
        "source_server_map_path": str(server_map) if server_map else "",
    }
    Path(args.output).write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


if __name__ == "__main__":
    main()

