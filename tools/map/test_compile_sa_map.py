from __future__ import annotations

import json
import struct
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import compile_sa_map


class CompileSaMapTest(unittest.TestCase):
    def test_client_map_keeps_three_contiguous_layers(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "9.dat"
            path.write_bytes(
                struct.pack("<II", 2, 1)
                + struct.pack("<6H", 101, 102, 201, 202, 0xC000, 3)
            )
            game_map = compile_sa_map.parse_client_map(path)

        self.assertEqual((2, 1), (game_map.width, game_map.height))
        self.assertEqual((101, 102), game_map.tiles)
        self.assertEqual((201, 202), game_map.objects)
        self.assertEqual((0xC000, 3), game_map.behaviors)

    def test_adrn_last_duplicate_image_number_wins(self) -> None:
        def record(frame_id: int, image_number: int) -> bytes:
            fields = [0] * 20
            fields[0] = frame_id
            fields[3] = 0xFFFFFFF0
            fields[4] = 0xFFFFFFE8
            fields[5] = 64
            fields[6] = 48
            fields[19] = image_number
            return struct.pack("<20I", *fields)

        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "adrn.bin"
            path.write_bytes(record(1001, 500) + record(1002, 500))
            parsed = compile_sa_map.parse_adrn(path)

        self.assertEqual(1002, parsed[500].frame_id)
        self.assertEqual((-16, -24), (parsed[500].offset_x, parsed[500].offset_y))

    def test_offset_metadata_requires_width_and_height(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "offset.yaml"
            path.write_text(
                "# frame_id: [offset_x, offset_y, width, height]\n"
                "10: [-32,-24,64,48]\n",
                encoding="utf-8",
            )
            parsed = compile_sa_map.parse_offsets(path, {10})
            self.assertEqual({10: (-32, -24, 64, 48)}, parsed)

            path.write_text("10: [-32,-24]\n", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "offset 格式非法"):
                compile_sa_map.parse_offsets(path, {10})

    def test_missing_yaml_offset_falls_back_to_adrn(self) -> None:
        adrn = {
            100: compile_sa_map.AdrnFrame(10, -32, -24, 64, 48),
            101: compile_sa_map.AdrnFrame(11, -30, -20, 64, 48),
        }
        offsets, counts = compile_sa_map.resolve_frame_offsets(
            {10, 11}, {10: (-32, -24, 64, 48)}, {100, 101}, adrn
        )
        self.assertEqual({10: (-32, -24), 11: (-30, -20)}, offsets)
        self.assertEqual(1, counts["offset.yaml"])
        self.assertEqual(1, counts["adrn"])

    def test_mapset_uses_fourth_column_and_server_walkability_rules(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "mapset.txt"
            path.write_text(
                "10 1 1 1 0\n"
                "11 1 1 0 0\n"
                "20 1 1 1 0\n"
                "21 1 1 0 0\n"
                "22 1 1 2 0\n",
                encoding="utf-8",
            )
            properties = compile_sa_map.parse_mapset(path)

        game_map = compile_sa_map.ClientMap(
            width=3,
            height=1,
            tiles=(10, 10, 11),
            objects=(20, 21, 22),
            behaviors=(0, 0, 0),
        )
        entry = properties[10]
        self.assertEqual(
            (1, 1, 1, 0),
            (
                entry.collision_width,
                entry.collision_height,
                entry.walkable,
                entry.has_height,
            ),
        )
        self.assertEqual(bytes([1, 0, 1]), compile_sa_map.build_walkable_data(game_map, properties))

    def test_mapset_collision_footprint_expands_right_and_up(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "mapset.txt"
            path.write_text(
                "0 1 1 1 0\n"
                "100 1 1 1 0\n"
                "12825 3 2 0 0\n",
                encoding="utf-8",
            )
            properties = compile_sa_map.parse_mapset(path)

        objects = [0] * 28
        objects[2 * 7 + 3] = 12825
        game_map = compile_sa_map.ClientMap(
            width=7,
            height=4,
            tiles=(100,) * 28,
            objects=tuple(objects),
            behaviors=(0,) * 28,
        )
        expanded_objects = compile_sa_map.expand_map_object_footprints(
            game_map, properties
        )
        expected_marker_cells = {
            1 * 7 + 3,
            1 * 7 + 4,
            1 * 7 + 5,
            2 * 7 + 4,
            2 * 7 + 5,
        }
        self.assertEqual(
            expected_marker_cells,
            {index for index, value in enumerate(expanded_objects) if value == 2},
        )
        self.assertEqual(12825, expanded_objects[2 * 7 + 3])
        self.assertEqual(6, compile_sa_map.build_walkable_data(game_map, properties).count(0))

    def test_mapwarp_exports_incoming_and_outgoing_edges(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            path = Path(temp_dir) / "mapwarp.txt"
            path.write_text(
                "NONE:NULL:2000,1,2:2001,3,4:NULL\n"
                "NONE:A:2002,5,6:2000,7,8:NULL\n",
                encoding="utf-8",
            )
            warps = compile_sa_map.parse_mapwarps(path, 2000)

        self.assertEqual(1, len(warps["outgoing"]))
        self.assertEqual(1, len(warps["incoming"]))
        self.assertEqual(2001, warps["outgoing"][0]["target"]["map_id"])
        self.assertEqual("A", warps["incoming"][0]["condition"])

    def test_texturepacker_sheet_keeps_trim_and_original_offset(self) -> None:
        frame_image = Image.new("RGBA", (2, 2), (255, 0, 0, 255))
        frame = compile_sa_map.PreparedFrame(
            frame_id=10,
            image=frame_image,
            source_size=(4, 5),
            trim_box=(1, 2, 3, 4),
            offset=(-32, -24),
            root_index=0,
        )
        with tempfile.TemporaryDirectory() as temp_dir:
            output = Path(temp_dir)
            sheets = compile_sa_map.write_atlases(output, {10: frame}, 64)
            sheet = json.loads((output / sheets[0]).read_text(encoding="utf-8"))

        sprite = sheet["textures"][0]["sprites"][0]
        self.assertEqual([-32, -24], sprite["offset"])
        self.assertEqual({"x": 1, "y": 2, "w": 2, "h": 3}, sprite["margin"])


if __name__ == "__main__":
    unittest.main()
