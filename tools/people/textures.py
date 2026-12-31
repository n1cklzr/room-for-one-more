#!/usr/bin/env python3
"""Converts one Rocketbox person's raw textures.
python3 -I tools/people/textures.py TEXTURE_FOLDER OUTPUT_FOLDER

The originals are from before physically based rendering: colour, normal and a
"specular" picture. This writes colour and normal as JPEG and builds one mask:
red = roughness, green = skin (for light scattering), blue = wettable cloth
on the body, eyeballs on the head."""
import pathlib
import sys

import numpy as np
from PIL import Image, ImageFilter

source, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)


def load(kind: str) -> Image.Image:
    return Image.open(next(source.glob(f"*_{kind}.tga")))


def grown(picture: Image.Image) -> np.ndarray:
    """Slightly blurred, so single bright pixels don't sparkle."""
    return np.asarray(picture.convert("L").filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255


def skin_mask(rgb: np.ndarray) -> np.ndarray:
    r, g, b = (rgb[..., i].astype(np.float32) + 1 for i in range(3))
    warm = np.clip((r / g - 1.12) / 0.15, 0, 1) * np.clip((2.3 - r / g) / 0.4, 0, 1)
    lit = np.clip((r - 60) / 50, 0, 1) * np.clip((r / b - 1.25) / 0.2, 0, 1)
    mask = Image.fromarray((warm * lit * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(9))
    return np.asarray(mask.filter(ImageFilter.GaussianBlur(6))).astype(np.float32) / 255


def save_mask(name: str, *channels: np.ndarray) -> None:
    data = np.stack([np.clip(c, 0, 1) * 255 for c in channels], -1).astype(np.uint8)
    Image.fromarray(data).save(out / f"{name}_mask.jpg", quality=93, subsampling=0)


for part in ("head", "body"):
    colour = load(f"{part}_color").convert("RGB")
    colour.save(out / f"{part}_color.jpg", quality=95, subsampling=0)
    load(f"{part}_normal").convert("RGB").save(out / f"{part}_normal.jpg", quality=95, subsampling=0)
    rgb, shine = np.asarray(colour), grown(load(f"{part}_specular"))
    height, width = shine.shape
    skin = skin_mask(rgb)
    if part == "head":
        v, u = np.mgrid[0:height, 0:width].astype(np.float32) / height
        inside = (v > 0.6) & (u < 0.36)  # mouth and eye share the lower left corner
        eye = inside & (u > 0.195) & (v > 0.84)
        skin[inside] = 0
        # skin is oily where the old picture shone; hair and beard stay satin
        rough = 0.56 - np.clip(shine * 2.2, 0, 0.24)
        rough = np.where(skin < 0.3, 0.62 - np.clip(shine * 1.2, 0, 0.2), rough)
        rough = np.where(inside, 0.28, rough)
        rough = np.where(eye, 0.06, rough)
        rough = np.where(inside, rough, np.maximum(rough, 0.36))
        cloth = np.asarray(Image.fromarray((eye * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(4))).astype(np.float32) / 255
    else:
        rough = np.where(skin > 0.5, 0.58 - np.clip(shine * 1.5, 0, 0.2), 0.88 - np.clip(shine * 1.4, 0, 0.6))
        cloth = 1 - skin
    save_mask(part, rough, skin, cloth)

if not list(source.glob("*_opacity_color.tga")):
    print(out.name, "is bald")
    sys.exit()
hair = np.array(load("opacity_color").convert("RGBA"))
# colour the see-through parts evenly: no dark fringes, and a much smaller file
near = np.asarray(Image.fromarray(hair[..., 3]).filter(ImageFilter.MaxFilter(17))) > 0
hair[~near, :3] = hair[hair[..., 3] > 128][:, :3].mean(0)
Image.fromarray(hair).save(out / "hair.png", optimize=True)
print(out.name, sum(f.stat().st_size for f in out.glob("*.*g")) // 1000, "KB")
