#!/usr/bin/env python3
"""Generate a simple AppIcon.icns: rounded blue tile with a white divider line."""
import os, struct, zlib, subprocess, tempfile

OUT = "/Users/travis/Documents/DockDivider/DockDivider/Resources"
SIZES = [16, 32, 64, 128, 256, 512, 1024]

def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag+data) & 0xffffffff)

def make_png(size):
    px = bytearray(size*size*4)
    r = size * 0.22  # corner radius
    bg = (54, 116, 235)
    white = (255, 255, 255)
    bar_w = max(2, int(size*0.09))
    x0 = size//2 - bar_w//2
    for y in range(size):
        for x in range(size):
            # rounded-rect mask
            cx = min(max(x, r), size-r)
            cy = min(max(y, r), size-r)
            inside = (x-cx)**2 + (y-cy)**2 <= r*r
            if not inside:
                continue
            i = (y*size+x)*4
            col, a = bg, 255
            if x0 <= x < x0+bar_w and size*0.2 <= y <= size*0.8:
                col = white
            px[i:i+4] = bytes((col[0], col[1], col[2], a))
    raw = bytearray()
    for y in range(size):
        raw.append(0)
        raw += px[y*size*4:(y+1)*size*4]
    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw),9)) + chunk(b"IEND", b"")

def main():
    iset = os.path.join(tempfile.gettempdir(), "dd_appicon.iconset")
    os.makedirs(iset, exist_ok=True)
    entries = [(16,"icon_16x16.png"),(32,"icon_16x16@2x.png"),(32,"icon_32x32.png"),
               (64,"icon_32x32@2x.png"),(128,"icon_128x128.png"),(256,"icon_128x128@2x.png"),
               (256,"icon_256x256.png"),(512,"icon_256x256@2x.png"),(512,"icon_512x512.png"),
               (1024,"icon_512x512@2x.png")]
    for s,name in entries:
        with open(os.path.join(iset,name),"wb") as f:
            f.write(make_png(s))
    subprocess.run(["iconutil","-c","icns",iset,"-o",os.path.join(OUT,"AppIcon.icns")],check=True)
    print("built AppIcon.icns")

if __name__ == "__main__":
    main()
