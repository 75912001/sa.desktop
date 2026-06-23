import os
import sys
import subprocess

# 将指定目录下的所有 BMP 转换为同目录下的 PNG（纯黑色像素转为透明）。
# 若多个 BMP 映射到同一 PNG 名，或目标 PNG 已存在，则报错退出。
# python convert_bmp_to_png.py "D:\sa\Assets\Character\1000102"

try:
    from PIL import Image
except ImportError:
    print("Pillow library not found. Attempting to install automatically...")
    try:
        subprocess.check_call([sys.executable, "-m", "pip", "install", "Pillow"])
        from PIL import Image
        print("Pillow installed successfully.")
    except Exception as e:
        print("Error: The 'Pillow' library is not installed and auto-installation failed.")
        print("Please install it manually using: pip install Pillow")
        sys.exit(1)


def _fail(msg: str) -> None:
    print(f"Error: {msg}", file=sys.stderr)
    sys.exit(1)


def process_images(directory: str) -> None:
    print(f"Processing directory: {directory}")

    if not os.path.isdir(directory):
        print(f"Error: Directory '{directory}' does not exist or is not a directory.")
        return

    files = [f for f in os.listdir(directory) if f.lower().endswith(".bmp")]
    print(f"Found {len(files)} BMP files.")

    targets = []
    seen_lower: dict[str, str] = {}
    for filename in files:
        save_name = os.path.splitext(filename)[0] + ".png"
        save_path = os.path.join(directory, save_name)
        key = os.path.normcase(save_path)
        if key in seen_lower:
            _fail(
                f"duplicate output name '{save_name}' "
                f"(from '{seen_lower[key]}' and '{filename}')"
            )
        seen_lower[key] = filename
        targets.append((filename, save_path))

    for filename, save_path in targets:
        if os.path.lexists(save_path):
            _fail(f"output file already exists, refusing to overwrite: {save_path}")

    count = 0

    for filename, save_path in targets:
        filepath = os.path.join(directory, filename)
        try:
            with Image.open(filepath) as img:
                width, height = img.size

                img = img.convert("RGBA")
                datas = img.getdata()

                newData = []
                for item in datas:
                    if item[0] == 0 and item[1] == 0 and item[2] == 0:
                        newData.append((0, 0, 0, 0))
                    else:
                        newData.append(item)

                img.putdata(newData)

                if img.size != (width, height):
                    print(f"Warning: Dimensions changed for {filename}!")
                    continue

                img.save(save_path, "PNG")

            count += 1
            if count % 100 == 0:
                print(f"Processed {count} images...")

        except Exception as e:
            print(f"Failed to convert {filename}: {e}")

    print(f"Conversion complete. {count} images saved to {directory}")


if __name__ == "__main__":
    if len(sys.argv) > 1:
        target_dir = sys.argv[1]
    else:
        target_dir = r"D:\sa\Assets\Ground"

    process_images(target_dir)
