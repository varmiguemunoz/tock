import sys
import numpy as np
from PIL import Image

SRC, OUT, PREVIEW = sys.argv[1], sys.argv[2], sys.argv[3]
SCALE = 4
COLS, ROWS = 8, 5

from scipy import ndimage

rgb = np.array(Image.open(SRC).convert("RGB")).astype(np.float32)
whiteness = 255 - rgb.min(axis=2)
foreground = whiteness > 40


def runs(mask):
    out, start = [], None
    for i, v in enumerate(mask):
        if v and start is None:
            start = i
        if not v and start is not None:
            out.append((start, i))
            start = None
    if start is not None:
        out.append((start, len(mask)))
    return out


row_bands = runs(foreground.any(axis=1))
col_bands = runs(foreground.any(axis=0))
assert len(row_bands) == ROWS and len(col_bands) == COLS

cells = []
for r0, r1 in row_bands:
    for c0, c1 in col_bands:
        m = foreground[r0:r1, c0:c1]
        ys, xs = np.nonzero(m)
        bottom = ys.max()
        base = xs[ys >= bottom - 8]
        anchor_x = c0 + (base.min() + base.max()) / 2
        cells.append(dict(box=(r0, r1, c0, c1), anchor=(anchor_x, r0 + bottom)))

H, W = foreground.shape
owner = np.full((H, W), -1, np.int32)
solid_px = np.zeros((H, W), bool)
for idx, cell in enumerate(cells):
    r0, r1, c0, c1 = cell["box"]
    owner[r0:r1, c0:c1] = idx
    outside = ~foreground[r0:r1, c0:c1]
    labels, _ = ndimage.label(outside)
    edge = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])))
    background = np.isin(labels, list(edge - {0})) | (labels == 0) & outside
    crop = rgb[r0:r1, c0:c1]
    purple = (crop[..., 2] > crop[..., 0] + 15) & foreground[r0:r1, c0:c1]
    for lab in set(np.unique(labels)) - edge - {0}:
        hole = labels == lab
        ring = ndimage.binary_dilation(hole, iterations=4) & ~hole
        if purple[ring].mean() < 0.3:
            background |= hole
    solid_px[r0:r1, c0:c1] = ~background

left = max(a["anchor"][0] - a["box"][2] for a in cells)
right = max(a["box"][3] - a["anchor"][0] for a in cells)
up = max(a["anchor"][1] - a["box"][0] for a in cells)
half_w = int(np.ceil(max(left, right) / SCALE)) + 1
cell_w = half_w * 2
cell_h = int(np.ceil((up + 1) / SCALE)) + 2
print("cell", cell_w, cell_h)

fg_pixels = rgb[foreground]
rng = np.random.default_rng(0)
sample = fg_pixels[rng.choice(len(fg_pixels), 60000, replace=False)]
sample = sample[(255 - sample.min(axis=1)) > 90]
k = 9
centers = sample[rng.choice(len(sample), k, replace=False)]
for _ in range(30):
    d = ((sample[:, None] - centers[None]) ** 2).sum(-1)
    lab = d.argmin(1)
    centers = np.array([sample[lab == i].mean(0) if (lab == i).any() else centers[i] for i in range(k)])
palette = np.vstack([centers.round().astype(int), [[250, 246, 235]]])
k += 1
for i in range(k):
    for j in range(i + 1, k):
        if ((palette[i] - palette[j]) ** 2).sum() < 32 ** 2:
            palette[j] = palette[i]
print("palette", palette.tolist())

lum = palette.mean(axis=1)
sat = palette.max(axis=1) - palette.min(axis=1)
shadow_idx = [i for i in range(k) if 50 < lum[i] < 120 and sat[i] < 40]
print("shadow", shadow_idx)

sheet = np.zeros((cell_h * ROWS, cell_w * COLS, 4), np.uint8)
for idx, cell in enumerate(cells):
    ax, ay = cell["anchor"]
    ox = int(round(ax - half_w * SCALE))
    oy = int(round(ay + 2 * SCALE - cell_h * SCALE))
    for py in range(cell_h):
        for px in range(cell_w):
            y0, x0 = oy + py * SCALE, ox + px * SCALE
            if y0 < 0 or x0 < 0 or y0 + SCALE > rgb.shape[0] or x0 + SCALE > rgb.shape[1]:
                continue
            block = rgb[y0:y0 + SCALE, x0:x0 + SCALE].reshape(-1, 3)
            solid = (solid_px[y0:y0 + SCALE, x0:x0 + SCALE] & (owner[y0:y0 + SCALE, x0:x0 + SCALE] == idx)).reshape(-1)
            solid &= ((255 - block.min(axis=1)) > 70) | (block.min(axis=1) > 215)
            if solid.sum() < (SCALE * SCALE) * 0.45:
                continue
            color = np.median(block[solid], axis=0)
            nearest = ((palette - color) ** 2).sum(1).argmin()
            r, c = divmod(idx, COLS)
            out = sheet[r * cell_h + py, c * cell_w + px]
            if nearest in shadow_idx:
                out[:] = (20, 14, 30, 90)
            else:
                out[:3] = palette[nearest]
                out[3] = 255

def despeckle(img):
    a = img[..., 3] > 0
    n = ndimage.convolve(a.astype(int), np.ones((3, 3), int), mode="constant") - a
    img[a & (n <= 1)] = 0
    return img


fragile = {(142, 128, 165), (250, 246, 235)}


def fix_orphans(img):
    h, w, _ = img.shape
    src = img.copy()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            px = tuple(src[y, x])
            if px[3] == 0 or (px[3] == 255 and px[:3] not in fragile):
                continue
            neigh = [tuple(src[y + dy, x + dx]) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]
            if neigh.count(px) >= 1:
                continue
            counts = {}
            for n in neigh:
                counts[n] = counts.get(n, 0) + 1
            best = max(counts, key=counts.get)
            img[y, x] = best
    return img


def drop_small_fragile(img):
    for color in fragile:
        mask = (img[..., :3] == color).all(-1) & (img[..., 3] == 255)
        labels, n = ndimage.label(mask, structure=np.ones((3, 3)))
        sizes = ndimage.sum(mask, labels, range(1, n + 1))
        for lab, size in enumerate(sizes, 1):
            if size < 6 and color != (250, 246, 235):
                img[labels == lab] = (20, 14, 30, 90)
    return img


sheet = despeckle(fix_orphans(drop_small_fragile(sheet)))
Image.fromarray(sheet).save(OUT)
big = Image.fromarray(sheet).resize((sheet.shape[1] * 4, sheet.shape[0] * 4), Image.NEAREST)
bg = Image.new("RGBA", big.size, (40, 36, 48, 255))
bg.alpha_composite(big)
bg.save(PREVIEW)
