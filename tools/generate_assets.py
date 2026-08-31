#!/usr/bin/env python3
"""Generate deterministic Plymouth-ready assets and animated previews."""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[1]
THEME = ROOT / "theme" / "whoami-cyber-v2"
SOURCE = ROOT / "design" / "beast-source.png"
PREVIEW = ROOT / "preview-v2.png"
PREVIEW_GIF = ROOT / "preview-animation.gif"

CYAN = (0, 214, 255, 255)
BLUE = (0, 117, 255, 255)
ICE = (224, 246, 255, 255)
DIM = (55, 125, 165, 180)
TRANSPARENT = (0, 0, 0, 0)


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/{name}", size)


def alpha_crop(image: Image.Image) -> Image.Image:
    rgba = image.convert("RGBA")
    box = rgba.getchannel("A").getbbox()
    if not box:
        raise ValueError("source logo has no visible pixels")
    return rgba.crop(box)


def contain(image: Image.Image, size: tuple[int, int], margin: int = 0) -> Image.Image:
    target = (size[0] - margin * 2, size[1] - margin * 2)
    clone = image.copy()
    clone.thumbnail(target, Image.Resampling.LANCZOS)
    out = Image.new("RGBA", size, TRANSPARENT)
    out.alpha_composite(clone, ((size[0] - clone.width) // 2, (size[1] - clone.height) // 2))
    return out


def glow_layer(alpha: Image.Image, color: tuple[int, int, int, int], radius: int) -> Image.Image:
    blurred = alpha.filter(ImageFilter.GaussianBlur(radius))
    layer = Image.new("RGBA", alpha.size, color)
    layer.putalpha(ImageEnhance.Brightness(blurred).enhance(color[3] / 255))
    return layer


def with_glow(image: Image.Image, strength: float = 1.0) -> Image.Image:
    alpha = image.getchannel("A")
    out = Image.new("RGBA", image.size, TRANSPARENT)
    out.alpha_composite(glow_layer(alpha, (0, 86, 255, int(105 * strength)), 18))
    out.alpha_composite(glow_layer(alpha, (0, 225, 255, int(90 * strength)), 7))
    out.alpha_composite(image)
    return out


def tint(image: Image.Image, rgb: tuple[int, int, int], alpha_scale: float = 1.0) -> Image.Image:
    out = Image.new("RGBA", image.size, (*rgb, 255))
    out.putalpha(ImageEnhance.Brightness(image.getchannel("A")).enhance(alpha_scale))
    return out


def text_center(text: str, fnt: ImageFont.FreeTypeFont, width: int, fill: tuple[int, int, int, int],
                spacing: int = 0) -> Image.Image:
    if spacing <= 0:
        box = fnt.getbbox(text)
        image = Image.new("RGBA", (width, box[3] - box[1] + 12), TRANSPARENT)
        draw = ImageDraw.Draw(image)
        draw.text(((width - (box[2] - box[0])) // 2, 4 - box[1]), text, font=fnt, fill=fill)
        return image

    widths = [fnt.getlength(ch) for ch in text]
    total = int(sum(widths) + spacing * max(0, len(text) - 1))
    image = Image.new("RGBA", (width, fnt.size + 18), TRANSPARENT)
    draw = ImageDraw.Draw(image)
    x = (width - total) / 2
    for ch, w in zip(text, widths):
        draw.text((x, 4), ch, font=fnt, fill=fill)
        x += w + spacing
    return image


def make_logo_assets(source: Image.Image) -> Image.Image:
    logo = contain(alpha_crop(source), (370, 400), 8)
    with_glow(logo, 0.9).save(THEME / "beast-logo.png", optimize=True)

    silhouette = tint(logo, (3, 15, 25), 0.94)
    silhouette.alpha_composite(glow_layer(logo.getchannel("A"), (0, 80, 175, 70), 14))
    silhouette.save(THEME / "beast-silhouette.png", optimize=True)

    for idx, strength in enumerate((0.25, 0.45, 0.75, 1.0, 0.68, 0.4)):
        pulse = Image.new("RGBA", logo.size, TRANSPARENT)
        pulse.alpha_composite(glow_layer(logo.getchannel("A"), (0, 205, 255, int(150 * strength)), 22))
        pulse.alpha_composite(glow_layer(logo.getchannel("A"), (0, 118, 255, int(130 * strength)), 9))
        pulse.alpha_composite(ImageEnhance.Brightness(logo).enhance(0.78 + strength * 0.25))
        pulse.save(THEME / f"beast-pulse-{idx}.png", optimize=True)

    random.seed(9137)
    for idx in range(8):
        canvas = Image.new("RGBA", logo.size, TRANSPARENT)
        canvas.alpha_composite(tint(logo, (0, 170, 255), 0.28), (5 if idx % 2 else -5, 0))
        canvas.alpha_composite(tint(logo, (210, 245, 255), 0.20), (-4 if idx % 2 else 4, 0))
        y = 0
        while y < logo.height:
            band = random.randint(14, 42)
            offset = random.choice((-15, -9, -4, 0, 5, 11, 17))
            segment = logo.crop((0, y, logo.width, min(logo.height, y + band)))
            canvas.alpha_composite(segment, (offset, y))
            y += band
        draw = ImageDraw.Draw(canvas)
        for _ in range(8):
            yy = random.randrange(20, logo.height - 10)
            length = random.randrange(40, 150)
            xx = random.randrange(10, logo.width - length)
            draw.rectangle((xx, yy, xx + length, yy + random.choice((1, 2))), fill=(0, 220, 255, 150))
        canvas.save(THEME / f"beast-glitch-{idx}.png", optimize=True)

    return logo


def make_hud_frames() -> list[Image.Image]:
    frames: list[Image.Image] = []
    size = 500
    center = size // 2
    for idx in range(16):
        image = Image.new("RGBA", (size, size), TRANSPARENT)
        draw = ImageDraw.Draw(image)
        angle = idx * 360 / 16
        draw.ellipse((36, 36, size - 36, size - 36), outline=(0, 88, 150, 90), width=1)
        draw.ellipse((55, 55, size - 55, size - 55), outline=(0, 184, 255, 54), width=1)
        draw.arc((28, 28, size - 28, size - 28), angle, angle + 66, fill=(0, 214, 255, 230), width=4)
        draw.arc((28, 28, size - 28, size - 28), angle + 180, angle + 250, fill=(0, 117, 255, 180), width=3)
        draw.arc((48, 48, size - 48, size - 48), -angle * 1.35, -angle * 1.35 + 98,
                 fill=(145, 232, 255, 175), width=2)
        draw.arc((69, 69, size - 69, size - 69), angle * 1.7 + 95, angle * 1.7 + 205,
                 fill=(0, 104, 210, 140), width=3)
        for tick in range(48):
            theta = math.radians(tick * 7.5 + angle)
            outer = 232 if tick % 4 else 238
            inner = outer - (9 if tick % 4 == 0 else 4)
            x1, y1 = center + math.cos(theta) * inner, center + math.sin(theta) * inner
            x2, y2 = center + math.cos(theta) * outer, center + math.sin(theta) * outer
            color = (0, 215, 255, 180) if tick % 4 == 0 else (40, 130, 180, 90)
            draw.line((x1, y1, x2, y2), fill=color, width=2 if tick % 4 == 0 else 1)
        for corner in ((70, 70), (430, 70), (70, 430), (430, 430)):
            x, y = corner
            draw.line((x - 12, y, x + 12, y), fill=(0, 175, 255, 90), width=1)
            draw.line((x, y - 12, x, y + 12), fill=(0, 175, 255, 90), width=1)
        image = image.filter(ImageFilter.GaussianBlur(0.25))
        image.save(THEME / f"hud-ring-{idx}.png", optimize=True)
        frames.append(image)
    return frames


def make_flare_and_scan() -> None:
    for idx, level in enumerate((0.25, 0.5, 0.8, 1.0)):
        image = Image.new("RGBA", (620, 80), TRANSPARENT)
        px = image.load()
        for y in range(image.height):
            for x in range(image.width):
                dx = abs(x - image.width / 2) / (image.width / 2)
                dy = abs(y - image.height / 2) / (image.height / 2)
                intensity = max(0.0, 1.0 - dx) ** 2.8 * max(0.0, 1.0 - dy) ** 5
                a = int(255 * intensity * level)
                px[x, y] = (0, int(135 + 90 * intensity), 255, a)
        draw = ImageDraw.Draw(image)
        draw.line((20, 40, 600, 40), fill=(205, 250, 255, int(230 * level)), width=1)
        image.save(THEME / f"flare-{idx}.png", optimize=True)

    scan = Image.new("RGBA", (400, 16), TRANSPARENT)
    draw = ImageDraw.Draw(scan)
    for y in range(16):
        distance = abs(y - 7.5) / 7.5
        draw.line((0, y, 399, y), fill=(0, 215, 255, int(160 * (1 - distance) ** 2)))
    scan.save(THEME / "scan-beam.png", optimize=True)


def glitch_text(base: Image.Image, idx: int) -> Image.Image:
    random.seed(1240 + idx)
    out = Image.new("RGBA", base.size, TRANSPARENT)
    out.alpha_composite(tint(base, (0, 184, 255), 0.25), (5, 0))
    y = 0
    while y < base.height:
        band = random.randint(6, 16)
        shift = random.choice((-12, -6, 0, 0, 5, 10))
        out.alpha_composite(base.crop((0, y, base.width, min(base.height, y + band))), (shift, y))
        y += band
    return out


def make_text_and_controls() -> tuple[Image.Image, Image.Image]:
    title = text_center("WHOAMI", font(64, True), 540, ICE, spacing=5)
    title_glow = glow_layer(title.getchannel("A"), (0, 126, 255, 115), 10)
    final_title = Image.new("RGBA", title.size, TRANSPARENT)
    final_title.alpha_composite(title_glow)
    final_title.alpha_composite(title)
    final_title.save(THEME / "title-final.png", optimize=True)
    for idx in range(6):
        glitch_text(final_title, idx).save(THEME / f"title-glitch-{idx}.png", optimize=True)

    subtitle = text_center("LINUX  //  CYBER KERNEL", font(17), 520, (170, 225, 245, 255), spacing=3)
    subtitle.save(THEME / "subtitle.png", optimize=True)
    status = text_center("SYSTEM INTEGRITY  •  BOOT SEQUENCE ACTIVE", font(11), 520,
                         (77, 176, 216, 230), spacing=1)
    status.save(THEME / "status.png", optimize=True)

    track = Image.new("RGBA", (500, 24), TRANSPARENT)
    d = ImageDraw.Draw(track)
    d.rounded_rectangle((1, 1, 498, 22), radius=11, fill=(1, 14, 24, 220), outline=(0, 135, 205, 225), width=2)
    d.line((14, 6, 484, 6), fill=(60, 165, 215, 55), width=1)
    track.save(THEME / "progress-track.png", optimize=True)

    fill = Image.new("RGBA", (470, 12), TRANSPARENT)
    fd = ImageDraw.Draw(fill)
    for x in range(fill.width):
        ratio = x / max(1, fill.width - 1)
        fd.line((x, 0, x, 11), fill=(0, int(145 + 95 * ratio), 255, 255))
    fill = fill.filter(ImageFilter.GaussianBlur(0.35))
    fill.save(THEME / "progress-fill.png", optimize=True)

    for name, rgb, alpha in (("dot-off.png", (15, 70, 100), 150), ("dot-on.png", (0, 220, 255), 255)):
        dot = Image.new("RGBA", (18, 18), TRANSPARENT)
        dd = ImageDraw.Draw(dot)
        dd.ellipse((5, 5, 12, 12), fill=(*rgb, alpha))
        if name == "dot-on.png":
            glow = Image.new("RGBA", dot.size, TRANSPARENT)
            glow.alpha_composite(glow_layer(dot.getchannel("A"), (0, 210, 255, 150), 4))
            glow.alpha_composite(dot)
            dot = glow
        dot.save(THEME / name, optimize=True)

    particle = Image.new("RGBA", (20, 20), TRANSPARENT)
    pd = ImageDraw.Draw(particle)
    pd.ellipse((8, 8, 11, 11), fill=CYAN)
    particle = with_glow(particle, 0.7)
    particle.save(THEME / "particle.png", optimize=True)

    panel = Image.new("RGBA", (600, 180), TRANSPARENT)
    panel_draw = ImageDraw.Draw(panel)
    panel_draw.rounded_rectangle((1, 1, 598, 178), radius=16, fill=(0, 9, 17, 242), outline=(0, 164, 235, 220), width=2)
    panel_draw.line((24, 42, 576, 42), fill=(0, 110, 165, 150), width=1)
    panel_draw.text((25, 14), "SECURE CONSOLE // AUTHENTICATION", font=font(15, True), fill=(116, 222, 255, 255))
    panel.save(THEME / "prompt-panel.png", optimize=True)

    entry = Image.new("RGBA", (520, 48), TRANSPARENT)
    ed = ImageDraw.Draw(entry)
    ed.rounded_rectangle((1, 1, 518, 46), radius=8, fill=(2, 19, 31, 245), outline=(0, 175, 245, 240), width=2)
    entry.save(THEME / "entry.png", optimize=True)
    bullet = Image.new("RGBA", (12, 12), TRANSPARENT)
    bd = ImageDraw.Draw(bullet)
    bd.ellipse((2, 2, 9, 9), fill=(0, 220, 255, 255))
    bullet.save(THEME / "bullet.png", optimize=True)
    return final_title, subtitle


def preview_frame(logo: Image.Image, rings: list[Image.Image], title: Image.Image, subtitle: Image.Image,
                  phase: int, stage: int) -> Image.Image:
    canvas = Image.new("RGB", (1280, 720), (0, 0, 0)).convert("RGBA")
    ring = rings[phase % len(rings)]
    if stage >= 2:
        canvas.alpha_composite(ring, ((1280 - ring.width) // 2, 18))
    logo_file = THEME / (f"beast-glitch-{phase % 8}.png" if stage == 1 else f"beast-pulse-{phase % 6}.png")
    active_logo = Image.open(logo_file).convert("RGBA")
    if stage >= 1:
        canvas.alpha_composite(active_logo, ((1280 - active_logo.width) // 2, 80))
    if stage >= 3:
        canvas.alpha_composite(title, ((1280 - title.width) // 2, 455))
        canvas.alpha_composite(subtitle, ((1280 - subtitle.width) // 2, 535))
        status = Image.open(THEME / "status.png").convert("RGBA")
        canvas.alpha_composite(status, ((1280 - status.width) // 2, 574))
        track = Image.open(THEME / "progress-track.png").convert("RGBA")
        fill = Image.open(THEME / "progress-fill.png").convert("RGBA")
        canvas.alpha_composite(track, ((1280 - track.width) // 2, 618))
        visible = max(1, int(fill.width * min(0.92, 0.18 + phase / 26)))
        canvas.alpha_composite(fill.crop((0, 0, visible, fill.height)), (405, 624))
    return canvas.convert("RGB")


def make_previews(logo: Image.Image, rings: list[Image.Image], title: Image.Image, subtitle: Image.Image) -> None:
    final = preview_frame(logo, rings, title, subtitle, 11, 3)
    final.save(PREVIEW, optimize=True)

    frames: list[Image.Image] = []
    durations: list[int] = []
    for idx in range(40):
        if idx < 4:
            frame = Image.new("RGB", (640, 360), (0, 0, 0))
        elif idx < 9:
            large = Image.new("RGBA", (1280, 720), (0, 0, 0, 255))
            flare = Image.open(THEME / f"flare-{min(3, idx - 4)}.png").convert("RGBA")
            large.alpha_composite(flare, ((1280 - flare.width) // 2, 320))
            frame = large.convert("RGB").resize((640, 360), Image.Resampling.LANCZOS)
        elif idx < 16:
            frame = preview_frame(logo, rings, title, subtitle, idx, 1).resize((640, 360), Image.Resampling.LANCZOS)
        elif idx < 24:
            frame = preview_frame(logo, rings, title, subtitle, idx, 2).resize((640, 360), Image.Resampling.LANCZOS)
        else:
            frame = preview_frame(logo, rings, title, subtitle, idx, 3).resize((640, 360), Image.Resampling.LANCZOS)
        frames.append(frame)
        durations.append(120)
    frames[0].save(PREVIEW_GIF, save_all=True, append_images=frames[1:], duration=durations, loop=0,
                   optimize=True, disposal=2)


def main() -> None:
    THEME.mkdir(parents=True, exist_ok=True)
    source = Image.open(SOURCE).convert("RGBA")
    logo = make_logo_assets(source)
    rings = make_hud_frames()
    make_flare_and_scan()
    title, subtitle = make_text_and_controls()
    make_previews(logo, rings, title, subtitle)


if __name__ == "__main__":
    main()
