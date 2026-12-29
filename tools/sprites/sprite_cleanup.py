#!/usr/bin/env python3
"""
sprite_cleanup.py - turn AI-generated sheets into clean game sprites for Kettle &
Clockwork (Godot 4).

Sizes in the config are art px (1 art px = 2 world px). A character's "detail"
is how many picture px one art px holds: 4 for the game's high-res art, which
also keeps soft edges and all its colours; 1 for pixel art (steps 1 and 5 below
make it hard-edged and limit its palette).

What it does, per sheet:
  1. Hard alpha: every pixel becomes fully transparent or fully opaque.
  2. Slices the sheet into sprites by the empty gaps between them
     (small stray bits like steam puffs stay with their sprite), or at fixed
     x lines per row ("cuts") when sprites touch.
  3. Removes the baked-in ground shadow at full size (optional, per sheet;
     add a Sprite2D shadow under the hero in Godot instead).
  4. Shrinks every sprite of one character by ONE scale factor, chosen so the
     character's reference pose is `target_height` art pixels tall.
  5. Locks all of a character's sprites to one shared palette (default 32 colours).
  6. Places each sprite in a fixed-size frame with the feet at the same anchor
     point, and writes Godot-ready strips (one row, `hframes` = frame count).
  7. With "mirror": true on a character, writes every `<anim>_left` strip by
     flipping its `<anim>_right`, frame by frame. A left strip that is also
     drawn is an error. Not for the Brute: his gauntlet would change arms.

  8. With "align": true on a sheet, the frames of one animation are lined up by
     their upper bodies, so a walk does not jitter sideways with its feet.
     "anchor" (per row, per picture: [x] or [x, y]) gives the spot it stands on
     instead, in sheet px, for a picture whose lowest part is not its feet (a
     hammer on the ground, a hole). "order": {"walk_right": [1, 2, 0]} on a character plays an
     animation's pictures in another order than the sheet's; one may come twice
     (step, stand, other step, stand).
     "cell": [w, h] on a sheet painted in equal cells shrinks each picture with
     its whole cell, so that a body that keeps still does not shimmer or move;
     "ground" is the line in the cell that they all stand on.

A character's "folder" (e.g. "enemies", "people", "props", "fx") puts it in
out/<folder>/<name>/ instead of out/<name>/.

Usage:
  python3 sprite_cleanup.py sprites.json out/

Requires: Pillow, numpy, scipy  (pip install pillow numpy scipy)
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ALPHA_CUT = 128          # source alpha below this = transparent
GAP_MERGE = 40           # px: column gaps smaller than this don't split sprites
MIN_SPRITE = 6           # px: ignore specks smaller than this


# ---------------------------------------------------------------- slicing
def runs(mask_1d, merge_gap=0):
    """Return (start, end) runs of True values, merging gaps < merge_gap."""
    out, start = [], None
    for i, v in enumerate(mask_1d):
        if v and start is None:
            start = i
        elif not v and start is not None:
            out.append([start, i])
            start = None
    if start is not None:
        out.append([start, len(mask_1d)])
    merged = []
    for r in out:
        if merged and r[0] - merged[-1][1] < merge_gap:
            merged[-1][1] = r[1]
        else:
            merged.append(r)
    return [tuple(r) for r in merged if r[1] - r[0] >= MIN_SPRITE]


def slice_sheet(rgba, cuts=None):
    """Rows by horizontal gaps, then sprites inside each row by vertical gaps.
    [cuts], when given, is one list of x positions per row: the row is split
    at exactly those lines instead (for sheets whose sprites touch)."""
    solid = rgba[..., 3] >= ALPHA_CUT
    rows = []
    for r, (y0, y1) in enumerate(runs(solid.any(1), merge_gap=8)):
        band = solid[y0:y1]
        sprites = []
        if cuts:
            edges = [0] + list(cuts[r]) + [band.shape[1]]
            spans = []
            for a, b in zip(edges, edges[1:]):
                xs = np.where(band[:, a:b].any(0))[0]
                if len(xs):
                    spans.append((a + xs[0], a + xs[-1] + 1))
        else:
            spans = runs(band.any(0), merge_gap=GAP_MERGE)
        for x0, x1 in spans:
            ys = np.where(band[:, x0:x1].any(1))[0]
            sprites.append((x0, y0 + ys[0], x1, y0 + ys[-1] + 1))
        rows.append(sprites)
    return rows


def body_height(rgba_crop):
    """Height of the largest connected blob (ignores detached steam, sparks)."""
    solid = rgba_crop[..., 3] >= ALPHA_CUT
    lab, n = nd.label(solid)
    if n == 0:
        return 0
    sizes = nd.sum(solid, lab, range(1, n + 1))
    biggest = 1 + int(np.argmax(sizes))
    ys = np.where((lab == biggest).any(1))[0]
    return ys[-1] - ys[0] + 1


# ---------------------------------------------------------------- scaling
def downscale(rgba_crop, scale):
    """Box-filter shrink with premultiplied alpha, then hard alpha."""
    h, w = rgba_crop.shape[:2]
    nw, nh = max(1, round(w / scale)), max(1, round(h / scale))
    a = rgba_crop[..., 3:4].astype(np.float32) / 255.0
    a = (a >= ALPHA_CUT / 255.0).astype(np.float32)          # hard alpha first
    pre = rgba_crop[..., :3].astype(np.float32) * a
    pre_img = Image.fromarray(np.clip(pre, 0, 255).astype(np.uint8))
    a_img = Image.fromarray((a[..., 0] * 255).astype(np.uint8))
    pre_s = np.asarray(pre_img.resize((nw, nh), Image.BOX)).astype(np.float32)
    a_s = np.asarray(a_img.resize((nw, nh), Image.BOX)).astype(np.float32) / 255.0
    rgb = np.where(a_s[..., None] > 0, pre_s / np.maximum(a_s[..., None], 1e-6), 0)
    out = np.zeros((nh, nw, 4), np.uint8)
    out[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
    out[..., 3] = np.where(a_s >= 0.5, 255, 0)
    return out


def shrink_soft(rgba_crop, scale):
    """High-res resize: smooth, with premultiplied alpha so edges stay clean."""
    h, w = rgba_crop.shape[:2]
    size = (max(1, round(w / scale)), max(1, round(h / scale)))
    a = rgba_crop[..., 3].astype(np.float32) / 255.0
    planes = [rgba_crop[..., i].astype(np.float32) * a for i in range(3)] + [a * 255.0]
    small = [np.asarray(Image.fromarray(p).resize(size, Image.LANCZOS)) for p in planes]
    alpha = np.clip(small[3], 0, 255)
    alpha[alpha < 8] = 0
    out = np.zeros((size[1], size[0], 4), np.uint8)
    for i in range(3):
        out[..., i] = np.clip(small[i] / np.maximum(alpha / 255.0, 1e-3), 0, 255) * (alpha > 0)
    out[..., 3] = alpha
    return out


# ---------------------------------------------------------------- shadow
def remove_shadow(spr, tol=10):
    """Remove the flat dark ground ellipse. Runs on the full-size source crop:
    floods from the bottom rows over pixels within `tol` of the shadow colour,
    staying in the lower 13% of the sprite, so boots and feet survive."""
    solid = spr[..., 3] > 0
    if not solid.any():
        return spr
    ys = np.where(solid.any(1))[0]
    bottom = ys[-1]
    seed_rows = spr[bottom - 1:bottom + 1][..., :3][solid[bottom - 1:bottom + 1]]
    if len(seed_rows) == 0:
        return spr
    shadow = np.median(seed_rows.reshape(-1, 3), axis=0)
    if shadow.max() > 90:                      # bottom isn't a dark shadow
        return spr
    dist = np.abs(spr[..., :3].astype(int) - shadow).max(2)
    cand = solid & (dist <= tol)
    top_limit = bottom - max(3, int(0.13 * (bottom - ys[0])))
    cand[:top_limit] = False
    lab, _ = nd.label(cand)
    seeds = set(np.unique(lab[bottom - 1:bottom + 1])) - {0}
    # Also the parts of the disc that a boot cuts off from its bottom rows.
    seeds |= set(np.unique(lab[nd.binary_opening(cand, np.ones((5, 5)))])) - {0}
    kill = np.isin(lab, list(seeds))
    # The disc is as dark as the boots' outlines. Keep what is really figure (not
    # the disc's thin rim or loose bits) and give it back a 2 px outline.
    left = solid & ~kill
    band = np.zeros_like(left)
    band[top_limit:] = True
    core = left & (~band | nd.binary_opening(left, np.ones((3, 3))))
    lab, n = nd.label(core)
    if n > 1:
        sizes = nd.sum(core, lab, range(1, n + 1))
        for i, box in enumerate(nd.find_objects(lab), 1):
            if sizes[i - 1] < 0.004 * sizes.max() and box[0].start >= top_limit:
                core[lab == i] = False
    keep = ~band | nd.binary_dilation(core, iterations=2)
    out = spr.copy()
    out[~(keep & solid), 3] = 0
    return out


# ---------------------------------------------------------------- palette
def build_palette(sprites, colours):
    """Median-cut palette where each distinct colour counts by the square root
    of how often it appears, so small areas (skin, eyes, gauges) keep their own
    colours instead of being swallowed by big dark areas."""
    allpx = np.concatenate([s[s[..., 3] > 0][:, :3] for s in sprites if (s[..., 3] > 0).any()])
    uniq, counts = np.unique(allpx, axis=0, return_counts=True)
    px = np.repeat(uniq, np.ceil(np.sqrt(counts)).astype(int), axis=0)
    side = int(np.ceil(np.sqrt(len(px))))
    pad = np.zeros((side * side, 3), np.uint8)
    pad[:len(px)] = px
    pad[len(px):] = px[0]
    img = Image.fromarray(pad.reshape(side, side, 3))
    return img.quantize(colors=colours, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)


def apply_palette(spr, pal_img):
    rgb = Image.fromarray(spr[..., :3])
    q = rgb.quantize(palette=pal_img, dither=Image.Dither.NONE).convert("RGB")
    out = spr.copy()
    out[..., :3] = np.asarray(q)
    out[spr[..., 3] == 0] = 0
    return out


# ---------------------------------------------------------------- framing
def feet_x(spr, detail=1):
    """The middle of the feet, in px from the picture's left edge."""
    solid = spr[..., 3] > (0 if detail == 1 else 127)
    bottom = np.where(solid.any(1))[0][-1] + 1
    xs = np.where(solid[max(0, bottom - 4 * detail):bottom].any(0))[0]
    return (xs.min() + xs.max() + 1) / 2


def aligned_feet(sprites, detail=1):
    """One standing spot per picture of an animation: the upper bodies lie on
    each other, and the feet are in the middle on average."""
    h = min(s.shape[0] for s in sprites) * 45 // 100
    w = max(s.shape[1] for s in sprites) * 3
    rows = np.zeros((len(sprites), h, w), np.float32)
    for i, s in enumerate(sprites):
        grey = s[:h, :, :3].mean(2) * 0.5 + 127.0
        rows[i, :, w // 3:w // 3 + s.shape[1]] = np.where(s[:h, :, 3] > 127, grey, 0)
    shifts = []
    reach = w // 6
    for other in rows:
        error = [np.abs(rows[0] - np.roll(other, d, 1)).mean() for d in range(-reach, reach + 1)]
        shifts.append(int(np.argmin(error)) - reach)
    middle = np.mean([feet_x(s, detail) + d for s, d in zip(sprites, shifts)])
    return [middle - d for d in shifts]


def place(spr, frame_w, frame_h, anchor_y, mode, detail=1, at_x=None):
    """Put sprite in a frame. mode 'feet': feet centre (or [at_x], px from the
    picture's left edge) at (w/2, anchor_y).
    mode 'center': bounding box centred in the frame."""
    solid = spr[..., 3] > (0 if detail == 1 else 127)
    ys, xs = np.where(solid)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    spr = spr[y0:y1, x0:x1]
    solid = solid[y0:y1, x0:x1]
    h, w = spr.shape[:2]
    if mode == "feet":
        foot_cx = feet_x(spr, detail) if at_x is None else at_x - x0
        ox, oy = round(frame_w / 2 - foot_cx), anchor_y - h
    else:
        ox, oy = (frame_w - w) // 2, (frame_h - h) // 2
    frame = np.zeros((frame_h, frame_w, 4), np.uint8)
    clipped = False
    for yy in range(h):
        ty = oy + yy
        if not 0 <= ty < frame_h:
            clipped |= solid[yy].any()
            continue
        for_x0, for_x1 = max(0, ox), min(frame_w, ox + w)
        src = spr[yy, for_x0 - ox:for_x1 - ox]
        if (ox < 0 and solid[yy, :-ox].any()) or (ox + w > frame_w and solid[yy, frame_w - ox:].any()):
            clipped = True
        m = src[..., 3] > 0
        frame[ty, for_x0:for_x1][m] = src[m]
    return frame, clipped, (w, h)


def mirror_left(anims, name):
    """Adds a flipped <x>_left for every <x>_right. Each frame is flipped on
    its own, so their order and the feet's place stay the same."""
    for anim in [a for a in anims if a.endswith("_right")]:
        left = anim[:-len("_right")] + "_left"
        if left in anims:
            sys.exit(f"{name}: {left} is drawn and would also be mirrored")
        anims[left] = [f[:, ::-1].copy() for f in anims[anim]]


def checker(w, h, s=4):
    yy, xx = np.mgrid[0:h, 0:w]
    c = np.where(((yy // s) + (xx // s)) % 2, 70, 90).astype(np.uint8)
    return np.dstack([c, c, c + 10, np.full_like(c, 255)])


def preview(strips, scale=4, pad=8):
    """Stack strips on a checkerboard, scaled up for viewing."""
    width = max(s.shape[1] for _, s in strips) * scale + 2 * pad
    height = sum(s.shape[0] * scale + pad for _, s in strips) + pad
    canvas = Image.fromarray(checker(width, height, 8))
    y = pad
    for _, s in strips:
        im = Image.fromarray(s).resize((s.shape[1] * scale, s.shape[0] * scale), Image.NEAREST)
        canvas.alpha_composite(im, (pad, y))
        y += s.shape[0] * scale + pad
    return canvas


# ---------------------------------------------------------------- main
def drawn(characters, base):
    """The characters to make: one that is "waiting" for its sheets is left out
    until they are there."""
    return [c for c in characters
            if not c.get("waiting") or all((Path(base) / s["file"]).exists() for s in c["sheets"])]


def main(cfg_path, out_dir):
    cfg = json.loads(Path(cfg_path).read_text())
    base = Path(cfg_path).parent
    out_dir = Path(out_dir)
    report = []
    for char in drawn(cfg["characters"], base):
        name = char["name"]
        detail = char.get("detail", 1)
        target = char["target_height"] * detail
        cdir = out_dir / char.get("folder", "") / name
        (cdir / "frames").mkdir(parents=True, exist_ok=True)
        raw = []   # (anim, sprite_small, frame_w, frame_h, mode, at_x, px under the ground line)
        to_align = {}
        for sheet in char["sheets"]:
            rgba = np.asarray(Image.open(base / sheet["file"]).convert("RGBA"))
            rows = slice_sheet(rgba, sheet.get("cuts"))
            labels = sheet["rows"]
            if len(rows) != len(labels):
                sys.exit(f"{sheet['file']}: found {len(rows)} rows, config lists {len(labels)}")
            # reference height for this sheet
            ref_r, ref_c = sheet.get("ref", [0, 0])
            x0, y0, x1, y1 = rows[ref_r][ref_c]
            ref_crop = rgba[y0:y1, x0:x1].copy()
            ref_crop[..., 3] = np.where(ref_crop[..., 3] >= ALPHA_CUT, 255, 0)
            if sheet.get("remove_shadow", True):
                ref_crop = remove_shadow(ref_crop, sheet.get("shadow_tolerance", 10))
            ref_h = body_height(ref_crop)
            scale = ref_h / (target * sheet.get("ref_pose_factor", 1.0))
            report.append(f"{name}/{sheet['file']}: ref body {ref_h}px -> scale 1/{scale:.2f}")
            for r, (row, lab) in enumerate(zip(rows, labels)):
                anims = lab if isinstance(lab, list) else [lab]
                # one name per sprite, or one name for the whole row
                if len(anims) == 1:
                    anims = anims * len(row)
                if len(anims) != len(row):
                    sys.exit(f"{sheet['file']} row {r}: {len(row)} sprites, labels {anims}")
                for i, ((x0, y0, x1, y1), anim) in enumerate(zip(row, anims)):
                    if "cell" in sheet:
                        # Shrunk with its whole cell, so what is the same in two
                        # pictures is the same afterwards, to the pixel.
                        cw, ch = sheet["cell"]
                        x0, y0 = i * cw, r * ch
                        crop = rgba[y0:y0 + ch, x0:x0 + cw].copy()
                    else:
                        crop = rgba[y0:y1, x0:x1].copy()
                    if detail == 1:
                        crop[..., 3] = np.where(crop[..., 3] >= ALPHA_CUT, 255, 0)
                    is_fx = anim.startswith("fx_")
                    if sheet.get("remove_shadow", True) and not is_fx:
                        crop = remove_shadow(crop, sheet.get("shadow_tolerance", 10))
                    spr = downscale(crop, scale) if detail == 1 else shrink_soft(crop, scale)
                    fw, fh = (char["fx_frame"] if is_fx else
                              char["attack_frame"] if anim in char.get("attack_anims", []) else
                              char["frame"])
                    fw, fh = fw * detail, fh * detail
                    spot = sheet["anchor"][r][i] if "anchor" in sheet else []
                    at_x = (spot[0] - x0) / scale if spot else None
                    under = round((y1 - spot[1]) / scale) if len(spot) > 1 else 0
                    if "cell" in sheet:
                        bottom = np.where((spr[..., 3] > (0 if detail == 1 else 127)).any(1))[0][-1] + 1
                        under = int(bottom) - round(sheet["ground"] / scale)
                    raw.append([anim, spr, fw, fh, "center" if is_fx else "feet", at_x, under])
                    if sheet.get("align"):
                        to_align.setdefault(anim, []).append(raw[-1])
        for group in to_align.values():
            for one, x in zip(group, aligned_feet([g[1] for g in group], detail)):
                one[5] = x
        if detail == 1:
            pal = build_palette([r[1] for r in raw], char.get("colours", 32))
            # palette swatch
            cols = np.array(pal.getpalette()[:3 * char.get("colours", 32)], np.uint8).reshape(-1, 3)
            Image.fromarray(np.repeat(np.repeat(cols[None], 16, 0), 16, 1)).save(cdir / f"{name}_palette.png")
        anims = {}
        for anim, spr, fw, fh, mode, at_x, under in raw:
            if detail == 1:
                spr = apply_palette(spr, pal)
            if mode == "center":   # grow fx frames to fit, in 16 px steps
                ys, xs = (spr[..., 3] > 0).nonzero()
                h, w = int(np.ptp(ys)) + 1, int(np.ptp(xs)) + 1
                fw, fh = max(fw, -(-w // (16 * detail)) * 16 * detail), max(fh, -(-h // (16 * detail)) * 16 * detail)
            frame, clipped, size = place(spr, fw, fh, char["anchor_y"] * detail + under, mode, detail, at_x)
            anims.setdefault(anim, []).append(frame)
            n = len(anims[anim]) - 1
            Image.fromarray(frame).save(cdir / "frames" / f"{name}_{anim}_{n}.png")
            if clipped:
                report.append(f"  WARNING {anim}_{n}: sprite {size} cut off by {fw}x{fh} frame")
        for anim, order in char.get("order", {}).items():
            if sorted(set(order)) != list(range(len(anims[anim]))):
                sys.exit(f"{name}: order of {anim} does not name every picture")
            anims[anim] = [anims[anim][i] for i in order]
        if char.get("mirror"):
            mirror_left(anims, name)
        strips = []
        for anim, frames in anims.items():
            strip = np.concatenate(frames, axis=1)
            Image.fromarray(strip).save(cdir / f"{name}_{anim}.png")
            strips.append((anim, strip))
            report.append(f"  {name}_{anim}.png  {len(frames)} frames of "
                          f"{frames[0].shape[1]}x{frames[0].shape[0]}")
        preview(strips, max(1, 4 // detail)).save(cdir.parent / f"{name}_preview.png")
    (out_dir / "report.txt").write_text("\n".join(report) + "\n")
    print("\n".join(report))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
