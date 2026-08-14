from __future__ import annotations

import argparse
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser(description="严格转换石器原服文本配置的字符编码.")
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--source", default="utf-8")
    parser.add_argument("--target", default="gb18030")
    args = parser.parse_args()

    input_path = Path(args.input)
    output_path = Path(args.output)
    text = input_path.read_bytes().decode(args.source, errors="strict")
    output_path.write_bytes(text.encode(args.target, errors="strict"))


if __name__ == "__main__":
    main()

