#!/usr/bin/env python3
"""Genera iconos PNG anti-aliased para Android (mipmap-*) y Fedora Linux (hicolor)."""

import math
import os
import cairo

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def rounded_rect(ctx: cairo.Context, x: float, y: float, w: float, h: float, r: float) -> None:
    r = min(r, w / 2.0, h / 2.0)
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    ctx.close_path()


def draw_icon(size: int, output_path: str, rounded_bg: bool = True) -> None:
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    ctx = cairo.Context(surface)
    ctx.set_antialias(cairo.ANTIALIAS_BEST)

    scale = size / 512.0
    ctx.scale(scale, scale)

    # Fondo con degradado radial obsidiana-esmeralda
    bg_grad = cairo.RadialGradient(256, 164, 18, 256, 256, 355)
    bg_grad.add_color_stop_rgb(0.0, 0x1C / 255.0, 0x33 / 255.0, 0x24 / 255.0)
    bg_grad.add_color_stop_rgb(0.55, 0x11 / 255.0, 0x17 / 255.0, 0x14 / 255.0)
    bg_grad.add_color_stop_rgb(1.0, 0x09 / 255.0, 0x0B / 255.0, 0x0A / 255.0)

    if rounded_bg:
        rounded_rect(ctx, 24, 24, 464, 464, 112)
    else:
        ctx.rectangle(0, 0, 512, 512)
    ctx.set_source(bg_grad)
    ctx.fill()

    if rounded_bg:
        rounded_rect(ctx, 26, 26, 460, 460, 110)
        ctx.set_source_rgba(1.0, 1.0, 1.0, 0.09)
        ctx.set_line_width(4.0)
        ctx.stroke()

    # Halo suave verde
    glow = cairo.RadialGradient(256, 256, 40, 256, 256, 196)
    glow.add_color_stop_rgba(0.0, 0x1D / 255.0, 0xB9 / 255.0, 0x54 / 255.0, 0.28)
    glow.add_color_stop_rgba(1.0, 0x1D / 255.0, 0xB9 / 255.0, 0x54 / 255.0, 0.0)
    ctx.arc(256, 256, 196, 0, 2 * math.pi)
    ctx.set_source(glow)
    ctx.fill()

    # Disco principal verde Melodrome
    disc_grad = cairo.LinearGradient(120, 100, 392, 412)
    disc_grad.add_color_stop_rgb(0.0, 0x2C / 255.0, 0xE8 / 255.0, 0x6F / 255.0)
    disc_grad.add_color_stop_rgb(0.55, 0x1D / 255.0, 0xB9 / 255.0, 0x54 / 255.0)
    disc_grad.add_color_stop_rgb(1.0, 0x12 / 255.0, 0x8A / 255.0, 0x3C / 255.0)
    ctx.arc(256, 256, 154, 0, 2 * math.pi)
    ctx.set_source(disc_grad)
    ctx.fill()

    # Surco sutil de vinilo interior
    ctx.arc(256, 256, 134, 0, 2 * math.pi)
    ctx.set_source_rgba(0x08 / 255.0, 0x14 / 255.0, 0x0C / 255.0, 0.16)
    ctx.set_line_width(3.0)
    ctx.stroke()

    # Ecualizador en forma de "M"
    bars = [
        (148, 176, 32, 160),
        (194, 204, 32, 104),
        (240, 230, 32, 72),
        (286, 204, 32, 104),
        (332, 176, 32, 160),
    ]
    ctx.set_source_rgb(0x0A / 255.0, 0x12 / 255.0, 0x0D / 255.0)
    for x, y, w, h in bars:
        rounded_rect(ctx, x, y, w, h, 16)
        ctx.fill()

    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    surface.write_to_png(output_path)


def main() -> None:
    # 1. Iconos Linux Desktop (hicolor + icono embebido en bundle GTK)
    linux_sizes = [48, 64, 128, 256, 512]
    for sz in linux_sizes:
        out = os.path.join(
            ROOT, "packaging", "icons", f"melodrome_{sz}.png"
        )
        draw_icon(sz, out, rounded_bg=True)
        print(f"Linux icon: {out}")

    # 2. Iconos Android legacy mipmap (para launchers antiguos y exploradores de archivos)
    android_mipmaps = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, sz in android_mipmaps.items():
        out = os.path.join(
            ROOT, "android", "app", "src", "main", "res", folder, "ic_launcher.png"
        )
        draw_icon(sz, out, rounded_bg=True)
        print(f"Android mipmap: {out}")


if __name__ == "__main__":
    main()
