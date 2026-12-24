#!/usr/bin/env python3
"""Puts a film's frames into one animated WebP: encode.py FOLDER OUT.webp.
Frames that are the same are shown for longer instead. Needs Pillow."""
import json
import sys
from pathlib import Path

from PIL import Image

folder, out = Path(sys.argv[1]), Path(sys.argv[2])
images, times = [], []
for name, ms in json.loads((folder / "frames.json").read_text()):
    image = Image.open(folder / name).convert("RGB")
    if images and image.tobytes() == images[-1].tobytes():
        times[-1] += ms
    else:
        images.append(image)
        times.append(ms)
out.parent.mkdir(parents=True, exist_ok=True)
images[0].save(
    out,
    save_all=True,
    append_images=images[1:],
    duration=times,
    loop=0,
    quality=70,
    method=6,
    minimize_size=True,
    allow_mixed=True,
)
print(f"{out.name}: {len(images)} frames, {sum(times) / 1000:.0f} s, {out.stat().st_size // 1024} KiB")
