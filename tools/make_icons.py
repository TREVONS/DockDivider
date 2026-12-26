#!/usr/bin/env python3
"""Generate .icns files for DockDivider separator styles (no third-party deps)."""
import os
import struct
import zlib
import subprocess

OUT_DIR = "/Users/travis/Documents/DockDivider/DockDivider/Resources/Separators"
CANVAS = 1024

# Each icon is a *preview of the gap width*, drawn as two pale "app blocks"
# with a transparent vertical gap between them. Wider gap = wider style.
# Colors are semi-transparent gray so they read on light and dark backgrounds.
# style -> preview gap width as a fraction of the canvas. Values grow linearly
# with the real widths: 0.5 / 1 / 1.5 / 2 / 2.5 / 3 icon slots.
STYLES = {
    "thin":        0.08,   # 极细缝   ≈ 1/2 图标
    "dotted":      0.15,   # 细缝     ≈ 1 图标
    "dashed":      0.22,   # 中缝     ≈ 1.5 图标
    "transparent": 0.29,   # 标准缝   ≈ 2 图标
    "solid":       0.36,   # 宽缝     ≈ 2.5 图标
    "bold":        0.43,   # 超宽缝   ≈ 3 图标
}

BLOCK_RGB = (150, 150, 150)
BLOCK_ALPHA = 210


def png_chunk(tag: bytes, data: bytes) -> bytes:
    return (struct.pack(">I", len(data)) + tag + data +
            struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))


def make_pixels(size: int, style: str) -> bytearray:
    gap_frac = STYLES[style]
    px = bytearray(size * size * 4)  # RGBA, zero = transparent

    # Two rounded "app blocks" on either side; the clear strip between them is
    # the gap being previewed.
    gap_w = max(2, int(round(size * gap_frac)))
    gx0 = (size - gap_w) // 2
    gx1 = gx0 + gap_w
    y_top = int(size * 0.28)
    y_bot = int(size * 0.72)
    margin = max(1, int(size * 0.10))
    radius = max(2, int(size * 0.10))

    def in_rounded_block(x, y, bx0, bx1):
        if not (bx0 <= x < bx1 and y_top <= y < y_bot):
            return False
        # corner rounding
        cx = None
        cy = None
        if x < bx0 + radius: cx = bx0 + radius
        elif x >= bx1 - radius: cx = bx1 - radius - 1
        if y < y_top + radius: cy = y_top + radius
        elif y >= y_bot - radius: cy = y_bot - radius - 1
        if cx is not None and cy is not None:
            return (x - cx) ** 2 + (y - cy) ** 2 <= radius * radius
        return True

    left = (margin, gx0)
    right = (gx1, size - margin)
    for y in range(y_top, y_bot):
        for x in range(size):
            if in_rounded_block(x, y, *left) or in_rounded_block(x, y, *right):
                i = (y * size + x) * 4
                px[i] = BLOCK_RGB[0]
                px[i + 1] = BLOCK_RGB[1]
                px[i + 2] = BLOCK_RGB[2]
                px[i + 3] = BLOCK_ALPHA
    return px


def write_png(path: str, size: int, style: str):
    px = make_pixels(size, style)
    raw = bytearray()
    for y in range(size):
        raw.append(0)  # filter type 0
        raw += px[y * size * 4:(y + 1) * size * 4]
    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    data = (b"\x89PNG\r\n\x1a\n" +
            png_chunk(b"IHDR", ihdr) +
            png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) +
            png_chunk(b"IEND", b""))
    with open(path, "wb") as f:
        f.write(data)


ICPNS = {
    16: 16, 32: 32, 128: 128, 256: 256, 512: 512,
}

def build_icns(style: str):
    import tempfile
    iconset = os.path.join(tempfile.gettempdir(), "dd_iconset_%s.iconset" % style)
    os.makedirs(iconset, exist_ok=True)
    entries = [
        ("icon_16x16.png", 16),
        ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32),
        ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128),
        ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256),
        ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512),
        ("icon_512x512@2x.png", 1024),
    ]
    for name, size in entries:
        write_png(os.path.join(iconset, name), size, style)
    icns_path = os.path.join(OUT_DIR, "%s.icns" % style)
    subprocess.run(["iconutil", "-c", "icns", iconset, "-o", icns_path], check=True)
    print("built", icns_path)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for style in STYLES:
        build_icns(style)


if __name__ == "__main__":
    main()
