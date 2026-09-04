from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import struct
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageChops


Image.MAX_IMAGE_PIXELS = None

MAP_HEADER_SIZE = 8
MAP_LAYER_COUNT = 3
ADRN_RECORD_SIZE = 80
ATLAS_PADDING = 2
ATLAS_BORDER = 1
MAP_PARTS_START = 10000
MAPSET_GENERATED_OBJECTS = (2, 1, 0, 3, 4)
CLIENT_PRIORITY_TYPE_3_IMAGE_NUMBERS = frozenset(
    (*range(10132, 10137), *range(12802, 12812))
)
OFFSET_PATTERN = re.compile(
    r"^\s*(\d+)\s*:\s*\[\s*(-?\d+)\s*,\s*(-?\d+)\s*,"
    r"\s*(\d+)\s*,\s*(\d+)\s*\]\s*$"
)


@dataclass(frozen=True)
class ClientMap:
    width: int
    height: int
    tiles: tuple[int, ...]
    objects: tuple[int, ...]
    behaviors: tuple[int, ...]


@dataclass(frozen=True)
class AdrnFrame:
    frame_id: int
    offset_x: int
    offset_y: int
    width: int
    height: int
    footprint_x: int = 1
    footprint_y: int = 1
    hit_flag: int = 0
    priority_type: int = 0


@dataclass(frozen=True)
class MapsetEntry:
    collision_width: int
    collision_height: int
    walkable: int
    has_height: int


@dataclass(frozen=True)
class ResourceCandidate:
    path: Path
    root_index: int


@dataclass
class PreparedFrame:
    frame_id: int
    image: Image.Image
    source_size: tuple[int, int]
    trim_box: tuple[int, int, int, int]
    offset: tuple[int, int]
    root_index: int


@dataclass(frozen=True)
class AtlasPlacement:
    frame_id: int
    page_index: int
    x: int
    y: int


def parse_client_map(path: Path) -> ClientMap:
    data = path.read_bytes()
    if len(data) < MAP_HEADER_SIZE:
        raise ValueError(f"地图文件过短: {path}")

    width, height = struct.unpack_from("<II", data, 0)
    if width <= 0 or height <= 0:
        raise ValueError(f"地图尺寸非法: {width}x{height}")

    cell_count = width * height
    expected_size = MAP_HEADER_SIZE + cell_count * MAP_LAYER_COUNT * 2
    if len(data) != expected_size:
        raise ValueError(
            f"地图长度错误: expected={expected_size}, actual={len(data)}, path={path}"
        )

    values = struct.unpack_from(f"<{cell_count * MAP_LAYER_COUNT}H", data, 8)
    return ClientMap(
        width=width,
        height=height,
        tiles=values[:cell_count],
        objects=values[cell_count : cell_count * 2],
        behaviors=values[cell_count * 2 :],
    )


def iter_adrn_records(path: Path):
    data = path.read_bytes()
    if len(data) % ADRN_RECORD_SIZE != 0:
        raise ValueError(
            f"ADRN 长度不是 {ADRN_RECORD_SIZE} 的整数倍: {len(data)}, path={path}"
        )

    for record_offset in range(0, len(data), ADRN_RECORD_SIZE):
        frame_id = struct.unpack_from("<I", data, record_offset)[0]
        offset_x = struct.unpack_from("<i", data, record_offset + 12)[0]
        offset_y = struct.unpack_from("<i", data, record_offset + 16)[0]
        width = struct.unpack_from("<I", data, record_offset + 20)[0]
        height = struct.unpack_from("<I", data, record_offset + 24)[0]
        footprint_x = data[record_offset + 28]
        footprint_y = data[record_offset + 29]
        raw_hit = struct.unpack_from("<H", data, record_offset + 30)[0]
        image_number = struct.unpack_from("<I", data, record_offset + 76)[0]
        priority_type = raw_hit // 100
        if image_number in CLIENT_PRIORITY_TYPE_3_IMAGE_NUMBERS:
            priority_type = 3
        yield image_number, AdrnFrame(
            frame_id=frame_id,
            offset_x=offset_x,
            offset_y=offset_y,
            width=width,
            height=height,
            footprint_x=footprint_x,
            footprint_y=footprint_y,
            hit_flag=raw_hit % 100,
            priority_type=priority_type,
        )


def parse_adrn(path: Path) -> dict[int, AdrnFrame]:
    frames_by_image_number: dict[int, AdrnFrame] = {}
    for image_number, metadata in iter_adrn_records(path):
        if image_number == 0:
            continue

        # 原版客户端顺序读取 ADRN, 相同图号由最后一条记录覆盖前面的索引.
        frames_by_image_number[image_number] = metadata
    return frames_by_image_number


def parse_adrn_by_frame_id(path: Path) -> dict[int, AdrnFrame]:
    frames_by_id: dict[int, AdrnFrame] = {}
    for _image_number, metadata in iter_adrn_records(path):
        frames_by_id[metadata.frame_id] = metadata
    return frames_by_id


def parse_offsets(
    path: Path, required_frame_ids: set[int]
) -> dict[int, tuple[int, int, int, int]]:
    offsets: dict[int, tuple[int, int, int, int]] = {}
    seen_frame_ids: set[int] = set()
    with path.open("r", encoding="utf-8-sig") as offset_file:
        for line_number, raw_line in enumerate(offset_file, start=1):
            line = raw_line.strip()
            if not line or line.startswith("#"):
                continue
            match = OFFSET_PATTERN.fullmatch(line)
            if match is None:
                raise ValueError(f"offset 格式非法: path={path}, line={line_number}")
            frame_id = int(match.group(1))
            if frame_id <= 0 or frame_id in seen_frame_ids:
                raise ValueError(
                    f"offset frame_id 非法或重复: path={path}, "
                    f"line={line_number}, frame={frame_id}"
                )
            seen_frame_ids.add(frame_id)
            width = int(match.group(4))
            height = int(match.group(5))
            if width <= 0 or height <= 0:
                raise ValueError(
                    f"offset 尺寸非法: path={path}, line={line_number}, "
                    f"frame={frame_id}, size={(width, height)}"
                )
            if frame_id in required_frame_ids:
                offsets[frame_id] = (
                    int(match.group(2)), int(match.group(3)), width, height
                )

    return offsets


def resolve_frame_offsets(
    required_frame_ids: set[int],
    yaml_offsets: dict[int, tuple[int, int, int, int]],
    image_numbers: set[int],
    adrn: dict[int, AdrnFrame],
) -> tuple[dict[int, tuple[int, int]], Counter[str]]:
    adrn_offsets_by_frame: dict[int, set[tuple[int, int]]] = defaultdict(set)
    for image_number in image_numbers:
        metadata = adrn[image_number]
        adrn_offsets_by_frame[metadata.frame_id].add(
            (metadata.offset_x, metadata.offset_y)
        )

    resolved: dict[int, tuple[int, int]] = {}
    source_counts: Counter[str] = Counter()
    for frame_id in sorted(required_frame_ids):
        adrn_offsets = adrn_offsets_by_frame.get(frame_id, set())
        if len(adrn_offsets) != 1:
            raise ValueError(
                f"同一帧在 ADRN 中存在不同偏移: frame={frame_id}, offsets={sorted(adrn_offsets)}"
            )
        adrn_offset = next(iter(adrn_offsets))
        if frame_id in yaml_offsets:
            yaml_offset = yaml_offsets[frame_id][:2]
            if yaml_offset != adrn_offset:
                raise ValueError(
                    f"offset.yaml 与 ADRN 偏移冲突: frame={frame_id}, "
                    f"offset.yaml={yaml_offset}, adrn={adrn_offset}"
                )
            resolved[frame_id] = yaml_offset
            source_counts["offset.yaml"] += 1
        else:
            # 原版 ADRN 是地图图号到帧号和绘制偏移的最终来源. offset.yaml 缺项时保留原版值,
            # 同时在编译结果中单独计数, 避免把回退数据误报成 YAML 已覆盖.
            resolved[frame_id] = adrn_offset
            source_counts["adrn"] += 1
    return resolved, source_counts


def index_resource_candidates(
    roots: list[Path], required_frame_ids: set[int]
) -> dict[int, list[ResourceCandidate]]:
    candidates: dict[int, list[ResourceCandidate]] = defaultdict(list)
    for root_index, root in enumerate(roots):
        if not root.is_dir():
            raise FileNotFoundError(f"素材目录不存在: {root}")
        for path in root.rglob("*"):
            if not path.is_file() or path.suffix.lower() not in {".bmp", ".png"}:
                continue
            try:
                frame_id = int(path.stem)
            except ValueError:
                continue
            if frame_id in required_frame_ids:
                candidates[frame_id].append(ResourceCandidate(path, root_index))

    missing = sorted(required_frame_ids - candidates.keys())
    if missing:
        raise FileNotFoundError(f"素材目录缺少地图帧: {missing}")
    for frame_candidates in candidates.values():
        frame_candidates.sort(key=lambda candidate: (candidate.root_index, str(candidate.path)))
    return candidates


def load_normalized_rgba(path: Path) -> Image.Image:
    with Image.open(path) as source:
        image = source.convert("RGBA")
    red, green, blue, _alpha = image.split()
    non_black = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    image.putalpha(non_black.point(lambda value: 0 if value == 0 else 255))
    return image


def image_digest(image: Image.Image) -> str:
    digest = hashlib.sha256()
    digest.update(struct.pack("<II", image.width, image.height))
    digest.update(image.tobytes())
    return digest.hexdigest()


def prepare_frames(
    candidates_by_frame: dict[int, list[ResourceCandidate]],
    offsets: dict[int, tuple[int, int]],
) -> tuple[dict[int, PreparedFrame], Counter[int]]:
    prepared: dict[int, PreparedFrame] = {}
    source_counts: Counter[int] = Counter()
    for frame_id in sorted(candidates_by_frame):
        candidates = candidates_by_frame[frame_id]
        chosen = candidates[0]
        chosen_image = load_normalized_rgba(chosen.path)
        chosen_digest = image_digest(chosen_image)
        conflicts: list[Path] = []
        for candidate in candidates[1:]:
            candidate_image = load_normalized_rgba(candidate.path)
            if image_digest(candidate_image) != chosen_digest:
                conflicts.append(candidate.path)
        if conflicts:
            conflict_paths = [chosen.path, *conflicts]
            raise ValueError(f"同一帧存在不同素材: frame={frame_id}, paths={conflict_paths}")

        alpha_bounds = chosen_image.getchannel("A").getbbox()
        if alpha_bounds is None:
            raise ValueError(f"地图帧完全透明: frame={frame_id}, path={chosen.path}")
        cropped = chosen_image.crop(alpha_bounds)
        prepared[frame_id] = PreparedFrame(
            frame_id=frame_id,
            image=cropped,
            source_size=chosen_image.size,
            trim_box=alpha_bounds,
            offset=offsets[frame_id],
            root_index=chosen.root_index,
        )
        source_counts[chosen.root_index] += 1
    return prepared, source_counts


def validate_adrn_metadata(
    image_numbers: set[int],
    adrn: dict[int, AdrnFrame],
    frames: dict[int, PreparedFrame],
    offsets: dict[int, tuple[int, int]],
) -> None:
    errors: list[str] = []
    for image_number in sorted(image_numbers):
        metadata = adrn[image_number]
        frame = frames[metadata.frame_id]
        if frame.source_size != (metadata.width, metadata.height):
            errors.append(
                f"图号 {image_number}/帧 {metadata.frame_id} 尺寸: "
                f"resource={frame.source_size}, adrn={(metadata.width, metadata.height)}"
            )
        if offsets[metadata.frame_id] != (metadata.offset_x, metadata.offset_y):
            errors.append(
                f"图号 {image_number}/帧 {metadata.frame_id} 偏移: "
                f"offset.yaml={offsets[metadata.frame_id]}, "
                f"adrn={(metadata.offset_x, metadata.offset_y)}"
            )
    if errors:
        preview = "\n".join(errors[:20])
        raise ValueError(f"ADRN 与素材或 offset.yaml 不一致:\n{preview}")


def pack_frames(
    frames: dict[int, PreparedFrame], atlas_size: int
) -> tuple[list[list[AtlasPlacement]], list[tuple[int, int]]]:
    if atlas_size < 64:
        raise ValueError(f"图集边长过小: {atlas_size}")

    ordered = sorted(
        frames.values(),
        key=lambda frame: (-frame.image.height, -frame.image.width, frame.frame_id),
    )
    pages: list[list[AtlasPlacement]] = [[]]
    page_sizes: list[tuple[int, int]] = [(1, 1)]
    page_index = 0
    x = ATLAS_BORDER
    y = ATLAS_BORDER
    row_height = 0

    for frame in ordered:
        width, height = frame.image.size
        if width + ATLAS_BORDER * 2 > atlas_size or height + ATLAS_BORDER * 2 > atlas_size:
            raise ValueError(
                f"单帧超过图集边长: frame={frame.frame_id}, size={frame.image.size}"
            )
        if x + width + ATLAS_BORDER > atlas_size:
            x = ATLAS_BORDER
            y += row_height + ATLAS_PADDING
            row_height = 0
        if y + height + ATLAS_BORDER > atlas_size:
            page_index += 1
            pages.append([])
            page_sizes.append((1, 1))
            x = ATLAS_BORDER
            y = ATLAS_BORDER
            row_height = 0

        pages[page_index].append(AtlasPlacement(frame.frame_id, page_index, x, y))
        used_width = max(page_sizes[page_index][0], x + width + ATLAS_BORDER)
        used_height = max(page_sizes[page_index][1], y + height + ATLAS_BORDER)
        page_sizes[page_index] = (used_width, used_height)
        x += width + ATLAS_PADDING
        row_height = max(row_height, height)
    return pages, page_sizes


def write_atlases(
    output_dir: Path,
    frames: dict[int, PreparedFrame],
    atlas_size: int,
) -> list[str]:
    pages, page_sizes = pack_frames(frames, atlas_size)
    sheet_names: list[str] = []
    for page_index, placements in enumerate(pages):
        base_name = f"map.atlas.{page_index:03d}"
        png_name = f"{base_name}.png"
        sheet_name = f"{base_name}.tpsheet"
        page = Image.new("RGBA", page_sizes[page_index], (0, 0, 0, 0))
        sprites: list[dict[str, object]] = []
        for placement in sorted(placements, key=lambda item: item.frame_id):
            frame = frames[placement.frame_id]
            page.alpha_composite(frame.image, (placement.x, placement.y))
            left, top, right, bottom = frame.trim_box
            sprites.append(
                {
                    "frameid": frame.frame_id,
                    "region": {
                        "x": placement.x,
                        "y": placement.y,
                        "w": frame.image.width,
                        "h": frame.image.height,
                    },
                    "margin": {
                        "x": left,
                        "y": top,
                        "w": frame.source_size[0] - (right - left),
                        "h": frame.source_size[1] - (bottom - top),
                    },
                    "offset": [frame.offset[0], frame.offset[1]],
                }
            )

        page.save(output_dir / png_name)
        sheet = {
            "textures": [
                {
                    "image": png_name,
                    "size": {"w": page.width, "h": page.height},
                    "sprites": sprites,
                }
            ]
        }
        (output_dir / sheet_name).write_text(
            json.dumps(sheet, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        sheet_names.append(sheet_name)
    return sheet_names


def parse_mapset(path: Path) -> dict[int, MapsetEntry]:
    properties_by_image: dict[int, MapsetEntry] = {}
    with path.open("r", encoding="utf-8", errors="replace") as mapset_file:
        for line_number, raw_line in enumerate(mapset_file, start=1):
            line = raw_line.strip()
            if not line or line.startswith("#"):
                continue
            fields = line.split()
            if len(fields) < 4:
                raise ValueError(f"mapset 行字段不足: path={path}, line={line_number}")
            image_number = int(fields[0])
            collision_width = int(fields[1])
            collision_height = int(fields[2])
            walkable = int(fields[3])
            has_height = int(fields[4])
            if collision_width < 0 or collision_height < 0:
                raise ValueError(
                    f"mapset 碰撞尺寸非法: path={path}, line={line_number}"
                )
            if walkable not in (0, 1, 2) or has_height not in (0, 1):
                raise ValueError(
                    f"mapset 通行或高度属性非法: path={path}, line={line_number}"
                )
            # 服务端 MAP_readMapConfFile() 从每行第4列开始读取 MAP_WALKABLE 等属性.
            # 前3列分别是图号和编辑器元数据, 不能把第2列误当成可行走标记.
            properties_by_image[image_number] = MapsetEntry(
                collision_width=collision_width,
                collision_height=collision_height,
                walkable=walkable,
                has_height=has_height,
            )
    return properties_by_image


def expand_map_object_footprints(
    game_map: ClientMap,
    properties_by_image: dict[int, MapsetEntry],
) -> tuple[int, ...]:
    objects = list(game_map.objects)
    for cell_index, image_number in enumerate(game_map.objects):
        if image_number <= MAP_PARTS_START:
            continue
        properties = properties_by_image.get(image_number)
        if properties is None:
            continue
        property_index = properties.walkable * 2 + properties.has_height
        generated_object = (
            MAPSET_GENERATED_OBJECTS[property_index]
            if property_index < len(MAPSET_GENERATED_OBJECTS)
            else 0
        )
        if generated_object == 0:
            continue

        anchor_x = cell_index % game_map.width
        anchor_y = cell_index // game_map.width
        if (
            anchor_x + properties.collision_width >= game_map.width
            or anchor_y - properties.collision_height < 0
        ):
            continue

        # 原版编辑器先把每行X轴镜像到内存, PutPart()再向内存坐标左上展开.
        # 换回DAT/Godot坐标后实际向X正方向、Y负方向展开, 并只填充空白物件格.
        for map_y in range(
            anchor_y,
            anchor_y - properties.collision_height,
            -1,
        ):
            if map_y <= 0:
                break
            for map_x in range(
                anchor_x,
                anchor_x + properties.collision_width,
            ):
                if map_x == anchor_x and map_y == anchor_y:
                    continue
                target_index = map_y * game_map.width + map_x
                if objects[target_index] > 0:
                    continue
                objects[target_index] = generated_object
    return tuple(objects)


def build_walkable_data(
    game_map: ClientMap,
    properties_by_image: dict[int, MapsetEntry],
) -> bytes:
    result = bytearray()
    expanded_objects = expand_map_object_footprints(game_map, properties_by_image)
    for tile, obj in zip(game_map.tiles, expanded_objects):
        tile_properties = properties_by_image.get(tile)
        object_properties = properties_by_image.get(obj)
        tile_walkable = tile_properties.walkable if tile_properties is not None else 0
        object_walkable = (
            object_properties.walkable if object_properties is not None else 0
        )
        # 对齐服务端 MAP_walkAbleFromPoint(): 物件0阻挡, 1继续检查地面,
        # 2无条件放行; 未配置值和其他值都明确视为阻挡.
        if object_walkable == 2:
            result.append(1)
        elif object_walkable == 1 and tile_walkable == 1:
            result.append(1)
        else:
            result.append(0)
    return bytes(result)


def parse_map_coord(value: str, path: Path, line_number: int) -> dict[str, int]:
    fields = value.split(",")
    if len(fields) != 3:
        raise ValueError(f"mapwarp 坐标格式非法: path={path}, line={line_number}")
    return {"map_id": int(fields[0]), "x": int(fields[1]), "y": int(fields[2])}


def parse_mapwarps(path: Path, map_id: int) -> dict[str, list[dict[str, object]]]:
    outgoing: list[dict[str, object]] = []
    incoming: list[dict[str, object]] = []
    with path.open("r", encoding="utf-8", errors="replace") as warp_file:
        for line_number, raw_line in enumerate(warp_file, start=1):
            line = raw_line.strip()
            if not line or line.startswith("#"):
                continue
            fields = line.split(":")
            if len(fields) != 5:
                raise ValueError(f"mapwarp 行字段数非法: path={path}, line={line_number}")
            source = parse_map_coord(fields[2], path, line_number)
            target = parse_map_coord(fields[3], path, line_number)
            warp = {
                "line": line_number,
                "command": fields[0],
                "condition": fields[1],
                "source": source,
                "target": target,
                "extra": fields[4],
            }
            if source["map_id"] == map_id:
                outgoing.append(warp)
            if target["map_id"] == map_id:
                incoming.append(warp)
    return {"outgoing": outgoing, "incoming": incoming}


def parse_spawn(value: str | None, game_map: ClientMap) -> tuple[int, int]:
    if value is None:
        return game_map.width // 2, game_map.height // 2
    fields = value.split(",")
    if len(fields) != 2:
        raise ValueError("--spawn 必须使用 x,y 格式")
    x, y = int(fields[0]), int(fields[1])
    if x < 0 or x >= game_map.width or y < 0 or y >= game_map.height:
        raise ValueError(f"默认坐标越界: ({x},{y}), map={game_map.width}x{game_map.height}")
    return x, y


def build_manifest(
    map_id: int,
    display_name: str,
    game_map: ClientMap,
    adrn: dict[int, AdrnFrame],
    image_numbers: set[int],
    atlas_sheets: list[str],
    spawn: tuple[int, int],
    warps: dict[str, list[dict[str, object]]],
    offset_source_counts: Counter[str],
) -> dict[str, object]:
    behavior_counts = Counter(game_map.behaviors)
    connected_map_ids = sorted(
        {
            int(warp["target"]["map_id"])
            for warp in warps["outgoing"]
        }
        | {
            int(warp["source"]["map_id"])
            for warp in warps["incoming"]
        }
    )
    return {
        "format": "sa-map-package-v1",
        "map_id": map_id,
        "display_name": display_name,
        "width": game_map.width,
        "height": game_map.height,
        "tile_half_size": [32, 24],
        "default_position": [spawn[0], spawn[1]],
        "map_data": "map.dat",
        "walkable_data": "walkable.bin",
        "atlas_sheets": atlas_sheets,
        "image_number_to_frame_id": {
            str(image_number): adrn[image_number].frame_id
            for image_number in sorted(image_numbers)
        },
        "behavior_counts": {
            str(behavior): count for behavior, count in sorted(behavior_counts.items())
        },
        "offset_source_counts": dict(sorted(offset_source_counts.items())),
        "warps": warps,
        "connected_map_ids": connected_map_ids,
    }


def compile_map(args: argparse.Namespace) -> None:
    map_path = Path(args.map_file).resolve()
    output_dir = Path(args.output).resolve()
    if output_dir.exists():
        raise FileExistsError(f"输出目录已存在, 为避免覆盖请先确认处理: {output_dir}")

    game_map = parse_client_map(map_path)
    adrn = parse_adrn(Path(args.adrn).resolve())
    image_numbers = {
        value for value in (*game_map.tiles, *game_map.objects) if value >= 100
    }
    missing_image_numbers = sorted(image_numbers - adrn.keys())
    if missing_image_numbers:
        raise KeyError(f"ADRN 缺少地图图号: {missing_image_numbers}")

    frame_ids = {adrn[image_number].frame_id for image_number in image_numbers}
    yaml_offsets = parse_offsets(Path(args.offsets).resolve(), frame_ids)
    offsets, offset_source_counts = resolve_frame_offsets(
        frame_ids, yaml_offsets, image_numbers, adrn
    )
    roots = [Path(root).resolve() for root in args.resource_root]
    candidates = index_resource_candidates(roots, frame_ids)
    frames, source_counts = prepare_frames(candidates, offsets)
    validate_adrn_metadata(image_numbers, adrn, frames, offsets)
    walkable_data = build_walkable_data(
        game_map, parse_mapset(Path(args.mapset).resolve())
    )
    warps = parse_mapwarps(Path(args.mapwarp).resolve(), args.map_id)
    spawn = parse_spawn(args.spawn, game_map)

    temporary_dir = output_dir.parent / f".{output_dir.name}.building"
    if temporary_dir.exists():
        raise FileExistsError(f"临时输出目录已存在: {temporary_dir}")
    temporary_dir.mkdir(parents=True)
    try:
        shutil.copyfile(map_path, temporary_dir / "map.dat")
        (temporary_dir / "walkable.bin").write_bytes(walkable_data)
        atlas_sheets = write_atlases(temporary_dir, frames, args.atlas_size)
        manifest = build_manifest(
            args.map_id,
            args.display_name,
            game_map,
            adrn,
            image_numbers,
            atlas_sheets,
            spawn,
            warps,
            offset_source_counts,
        )
        (temporary_dir / "manifest.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        temporary_dir.rename(output_dir)
    except Exception:
        shutil.rmtree(temporary_dir, ignore_errors=True)
        raise

    print(f"地图: {args.map_id} {args.display_name} {game_map.width}x{game_map.height}")
    print(f"图号: {len(image_numbers)}, 帧: {len(frame_ids)}, 图集: {len(atlas_sheets)}")
    print(f"可行走格: {sum(walkable_data)}/{len(walkable_data)}")
    print(f"传送: outgoing={len(warps['outgoing'])}, incoming={len(warps['incoming'])}")
    print(
        "偏移来源: "
        + ", ".join(
            f"{source}={count}" for source, count in sorted(offset_source_counts.items())
        )
    )
    for root_index, root in enumerate(roots):
        print(f"素材来源[{root_index}]: {source_counts[root_index]} 帧, {root}")
    print(f"输出: {output_dir}")


def build_argument_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="把石器时代原版 DAT 地图编译为 Godot 可读取的分层地图包."
    )
    parser.add_argument("--map-file", required=True, help="原版客户端 map/*.dat")
    parser.add_argument("--map-id", required=True, type=int, help="地图 ID")
    parser.add_argument("--display-name", required=True, help="地图显示名称")
    parser.add_argument("--adrn", required=True, help="原版客户端 adrn_*.bin")
    parser.add_argument("--offsets", required=True, help="server/docs/offset.yaml")
    parser.add_argument(
        "--resource-root",
        required=True,
        action="append",
        help="按优先级追加素材根目录, 可重复传入",
    )
    parser.add_argument("--mapset", required=True, help="服务端 mapset.txt")
    parser.add_argument("--mapwarp", required=True, help="服务端 mapwarp.txt")
    parser.add_argument("--spawn", help="默认显示坐标, 格式 x,y; 未传时使用地图中心")
    parser.add_argument("--atlas-size", type=int, default=4096, help="图集最大边长")
    parser.add_argument("--output", required=True, help="新地图包输出目录")
    return parser


def main() -> None:
    compile_map(build_argument_parser().parse_args())


if __name__ == "__main__":
    main()
