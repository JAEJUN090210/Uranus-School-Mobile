"""앱 아이콘을 만든다. 그림은 PC 앱의 icon.svg와 같다. 사용법: python tool/icons.py student 또는 teacher"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
DARK = (3, 45, 41, 255)
BRAND = (64, 224, 208, 255)
# 앱마다 바탕, 옮기는 칸, 나머지 칸의 색.
COLORS = {
    "student": (DARK, BRAND, (255, 255, 255, 56)),
    "teacher": (BRAND, DARK, (255, 255, 255, 140)),
}
# 빈칸(4번째 줄 끝)을 뺀 시간표의 칸.
CELLS = [(0, 0), (1, 0), (0, 1), (2, 1), (0, 2), (1, 2), (2, 2)]


GROUND, MOVING, CELL = COLORS[sys.argv[1]]


def artwork(background):
    """네 배로 그린 뒤 줄여서 가장자리를 매끄럽게 한다."""
    k = 4
    image = Image.new("RGBA", (SIZE * k, SIZE * k), background)
    cells = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(cells)
    for x, y in CELLS:
        left, top = 196 + 222 * x, 196 + 222 * y
        draw.rounded_rectangle(
            [left * k, top * k, (left + 188) * k, (top + 188) * k], 44 * k, CELL
        )
    image.alpha_composite(cells)
    moving = Image.new("RGBA", image.size)
    ImageDraw.Draw(moving).rounded_rectangle(
        [452 * k, 300 * k, 702 * k, 550 * k], 56 * k, MOVING
    )
    image.alpha_composite(moving.rotate(-10, Image.BICUBIC, center=(577 * k, 425 * k)))
    return image.resize((SIZE, SIZE), Image.LANCZOS)


def rounded(image):
    mask = Image.new("L", (SIZE * 4, SIZE * 4))
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, SIZE * 4, SIZE * 4], 224 * 4, 255)
    image = image.copy()
    image.putalpha(mask.resize((SIZE, SIZE), Image.LANCZOS))
    return image


def android(res):
    full = rounded(artwork(GROUND))
    # 적응형 아이콘은 108dp 중 가운데 72dp만 보인다.
    front = Image.new("RGBA", (1536, 1536))
    front.alpha_composite(artwork((0, 0, 0, 0)), (256, 256))
    for name, scale in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
        folder = res / f"mipmap-{name}"
        full.resize([round(48 * scale)] * 2, Image.LANCZOS).save(folder / "ic_launcher.png")
        front.resize([round(108 * scale)] * 2, Image.LANCZOS).save(
            folder / "ic_launcher_foreground.png"
        )


def ios(assets):
    full = artwork(GROUND).convert("RGB")
    for item in json.loads((assets / "Contents.json").read_text(encoding="utf8"))["images"]:
        if "filename" in item:
            size = float(item["size"].split("x")[0]) * float(item.get("scale", "1x")[:-1])
            full.resize([round(size)] * 2, Image.LANCZOS).save(assets / item["filename"])


app = Path(__file__).parent.parent / "apps" / sys.argv[1]
android(app / "android/app/src/main/res")
ios(app / "ios/Runner/Assets.xcassets/AppIcon.appiconset")
