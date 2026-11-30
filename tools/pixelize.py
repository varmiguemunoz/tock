import argparse
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

SHADOW_RGBA = (20, 14, 30, 90)
FOREGROUND_THRESHOLD = 40
SOLID_THRESHOLD = 70
BLOCK_COVERAGE = 0.45
MERGE_DISTANCE = 32
SMALL_COMPONENT = 6


def parse_args():
    parser = argparse.ArgumentParser(
        description="Turn a hand-drawn or AI-generated sprite sheet into a clean tock sprite sheet."
    )
    parser.add_argument("source", help="original sprite sheet (png, jpg...)")
    parser.add_argument("output", help="where to write the tock sheet, usually assets/pet.png")
    parser.add_argument("--preview", help="optional enlarged preview on a dark background")
    parser.add_argument("--cols", type=int, default=8, help="frames per row in the source (default 8)")
    parser.add_argument("--rows", type=int, default=5, help="rows in the source (default 5)")
    parser.add_argument("--frame", default="56x44", help="output frame size WxH (default 56x44)")
    parser.add_argument(
        "--pixel-size", type=float, default=0, help="source pixels per art pixel, 0 = fill the frame"
    )
    parser.add_argument("--colors", type=int, default=10, help="palette size before merging (default 10)")
    parser.add_argument("--no-shadow", action="store_true", help="do not treat the ground color as a shadow")
    return parser.parse_args()


def fail(message):
    sys.exit(f"pixelize: {message}")


def parse_frame(text):
    try:
        width, height = (int(part) for part in text.lower().split("x"))
    except ValueError:
        fail(f"--frame must look like 56x44, got {text}")
    return width, height


def background_color(rgb):
    patch = 8
    corners = [rgb[:patch, :patch], rgb[:patch, -patch:], rgb[-patch:, :patch], rgb[-patch:, -patch:]]
    return np.median(np.concatenate([c.reshape(-1, 3) for c in corners]), axis=0)


def color_distance(rgb, color):
    return np.abs(rgb - color).max(axis=-1)


def runs(mask):
    found, start = [], None
    for index, value in enumerate(mask):
        if value and start is None:
            start = index
        if not value and start is not None:
            found.append([start, index])
            start = None
    if start is not None:
        found.append([start, len(mask)])
    return found


def bands(mask, expected, axis_name):
    found = runs(mask)
    if len(found) < expected:
        fail(f"found {len(found)} {axis_name} but expected {expected}; check --cols/--rows")
    while len(found) > expected:
        gaps = [found[i + 1][0] - found[i][1] for i in range(len(found) - 1)]
        closest = int(np.argmin(gaps))
        found[closest][1] = found[closest + 1][1]
        del found[closest + 1]
    return found


def find_cells(foreground, cols, rows):
    row_bands = bands(foreground.any(axis=1), rows, "rows")
    col_bands = bands(foreground.any(axis=0), cols, "columns")
    cells = []
    for r0, r1 in row_bands:
        for c0, c1 in col_bands:
            cells.append(make_cell(foreground, r0, r1, c0, c1))
    return cells


def make_cell(foreground, r0, r1, c0, c1):
    ys, xs = np.nonzero(foreground[r0:r1, c0:c1])
    if len(ys) == 0:
        return {"box": (r0, r1, c0, c1), "anchor": ((c0 + c1) / 2, r1 - 1), "empty": True}
    bottom = ys.max()
    base = xs[ys >= bottom - 8]
    anchor_x = c0 + (base.min() + base.max()) / 2
    return {"box": (r0, r1, c0, c1), "anchor": (anchor_x, r0 + bottom), "empty": False}


def fitting_pixel_size(cells, frame_width, frame_height):
    reach_x = max(max(c["anchor"][0] - c["box"][2], c["box"][3] - c["anchor"][0]) for c in cells)
    reach_y = max(c["anchor"][1] - c["box"][0] + 1 for c in cells)
    return max(reach_x / (frame_width / 2 - 1), reach_y / (frame_height - 3))


def ground_color(rgb, cells):
    samples = [rgb[int(c["anchor"][1]) - 2, int(c["anchor"][0])] for c in cells if not c["empty"]]
    return np.median(np.array(samples), axis=0)


def solid_mask(rgb, foreground, cells, background, ground, use_shadow):
    height, width = foreground.shape
    owner = np.full((height, width), -1, np.int32)
    solid = color_distance(rgb, background) > SOLID_THRESHOLD
    for index, cell in enumerate(cells):
        r0, r1, c0, c1 = cell["box"]
        owner[r0:r1, c0:c1] = index
        crop = rgb[r0:r1, c0:c1]
        for hole in enclosed_holes(foreground[r0:r1, c0:c1]):
            if not use_shadow or not ringed_by(crop, hole, ground):
                solid[r0:r1, c0:c1] |= hole
    return owner, solid


def enclosed_holes(cell_foreground):
    labels, count = ndimage.label(~cell_foreground)
    edges = np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])
    outside = set(np.unique(edges))
    return [labels == label for label in range(1, count + 1) if label not in outside]


def ringed_by(crop, hole, color):
    ring = ndimage.binary_dilation(hole, iterations=4) & ~hole
    return (color_distance(crop[ring], color) < 40).mean() > 0.1


def build_palette(rgb, mask, size, ground):
    pixels = rgb[mask]
    if ground is not None:
        pixels = pixels[color_distance(pixels, ground) > 30]
    rng = np.random.default_rng(0)
    sample = pixels[rng.choice(len(pixels), min(60000, len(pixels)), replace=False)]
    centers = spread_centers(sample, size, rng)
    for _ in range(30):
        labels = ((sample[:, None] - centers[None]) ** 2).sum(-1).argmin(1)
        centers = np.array(
            [sample[labels == i].mean(0) if (labels == i).any() else centers[i] for i in range(size)]
        )
    palette = centers.round().astype(int)
    for i in range(size):
        for j in range(i + 1, size):
            if ((palette[i] - palette[j]) ** 2).sum() < MERGE_DISTANCE**2:
                palette[j] = palette[i]
    if ground is not None:
        palette = np.vstack([palette, ground.round().astype(int)])
    return palette


def spread_centers(sample, size, rng):
    centers = [sample[rng.integers(len(sample))]]
    for _ in range(size - 1):
        distance = ((sample[:, None] - np.array(centers)[None]) ** 2).sum(-1).min(1)
        centers.append(sample[rng.choice(len(sample), p=distance / distance.sum())])
    return np.array(centers)


def nearest(palette, color):
    return int(((palette - color) ** 2).sum(1).argmin())


def render(rgb, cells, columns, owner, solid, palette, shadow, pixel_size, frame_width, frame_height):
    rows = len(cells) // columns
    sheet = np.zeros((frame_height * rows, frame_width * columns, 4), np.uint8)
    for index, cell in enumerate(cells):
        row, col = divmod(index, columns)
        frame = sheet[
            row * frame_height : (row + 1) * frame_height, col * frame_width : (col + 1) * frame_width
        ]
        draw_frame(frame, rgb, cell, index, owner, solid, palette, shadow, pixel_size)
    return sheet


def draw_frame(frame, rgb, cell, index, owner, solid, palette, shadow, pixel_size):
    frame_height, frame_width, _ = frame.shape
    anchor_x, anchor_y = cell["anchor"]
    origin_x = anchor_x - frame_width / 2 * pixel_size
    origin_y = anchor_y + 2 * pixel_size - frame_height * pixel_size
    for py in range(frame_height):
        for px in range(frame_width):
            block = source_block(
                rgb, owner, solid, index, origin_x + px * pixel_size, origin_y + py * pixel_size, pixel_size
            )
            if block is None:
                continue
            color_index = nearest(palette, np.median(block, axis=0))
            if color_index == shadow:
                frame[py, px] = SHADOW_RGBA
            else:
                frame[py, px, :3] = palette[color_index]
                frame[py, px, 3] = 255


def source_block(rgb, owner, solid, index, x, y, size):
    x0, y0 = round(x), round(y)
    x1, y1 = round(x + size), round(y + size)
    if x0 < 0 or y0 < 0 or y1 > rgb.shape[0] or x1 > rgb.shape[1] or x1 <= x0 or y1 <= y0:
        return None
    inside = solid[y0:y1, x0:x1] & (owner[y0:y1, x0:x1] == index)
    if inside.mean() < BLOCK_COVERAGE:
        return None
    return rgb[y0:y1, x0:x1][inside]


def drop_isolated_pixels(sheet):
    opaque = sheet[..., 3] > 0
    neighbors = ndimage.convolve(opaque.astype(int), np.ones((3, 3), int), mode="constant") - opaque
    sheet[opaque & (neighbors <= 1)] = 0
    return sheet


def absorb_small_specks(sheet, darkest):
    colors = {tuple(c) for c in sheet[sheet[..., 3] == 255][:, :3]}
    for color in colors - {tuple(darkest)}:
        mask = (sheet[..., :3] == color).all(-1) & (sheet[..., 3] == 255)
        labels, count = ndimage.label(mask, structure=np.ones((3, 3)))
        sizes = ndimage.sum(mask, labels, range(1, count + 1))
        for label, size in enumerate(sizes, 1):
            if size < SMALL_COMPONENT and touches_shadow(sheet, labels == label):
                sheet[labels == label] = SHADOW_RGBA
    return sheet


def touches_shadow(sheet, speck):
    ring = ndimage.binary_dilation(speck, structure=np.ones((3, 3))) & ~speck
    neighbors = sheet[ring]
    shadow_like = (neighbors[:, 3] < 255).mean()
    return shadow_like > 0.5


def save_preview(sheet, path):
    big = Image.fromarray(sheet).resize((sheet.shape[1] * 4, sheet.shape[0] * 4), Image.NEAREST)
    canvas = Image.new("RGBA", big.size, (40, 36, 48, 255))
    canvas.alpha_composite(big)
    canvas.save(path)


def main():
    args = parse_args()
    frame_width, frame_height = parse_frame(args.frame)

    rgb = np.array(Image.open(args.source).convert("RGB")).astype(np.float32)
    background = background_color(rgb)
    foreground = color_distance(rgb, background) > FOREGROUND_THRESHOLD
    cells = find_cells(foreground, args.cols, args.rows)
    ground = ground_color(rgb, cells)
    owner, solid = solid_mask(rgb, foreground, cells, background, ground, not args.no_shadow)

    needed = fitting_pixel_size(cells, frame_width, frame_height)
    pixel_size = max(args.pixel_size, needed)
    if args.pixel_size and pixel_size > args.pixel_size:
        print(
            f"pixelize: --pixel-size {args.pixel_size} does not fit {frame_width}x{frame_height}, using {pixel_size:.2f}"
        )

    shadow_color = None if args.no_shadow else ground
    palette = build_palette(rgb, solid, args.colors, shadow_color)
    shadow = None if args.no_shadow else len(palette) - 1
    darkest = palette[int(palette.mean(axis=1).argmin())]

    sheet = render(
        rgb, cells, args.cols, owner, solid, palette, shadow, pixel_size, frame_width, frame_height
    )
    sheet = drop_isolated_pixels(absorb_small_specks(sheet, darkest))
    Image.fromarray(sheet).save(args.output)
    if args.preview:
        save_preview(sheet, args.preview)
    print(
        f"pixelize: {args.cols}x{args.rows} frames of {frame_width}x{frame_height}, pixel size {pixel_size:.2f} -> {args.output}"
    )


if __name__ == "__main__":
    main()
