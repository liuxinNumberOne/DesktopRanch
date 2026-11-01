#!/usr/bin/env python3
"""把羊驼动作图集切成游戏帧：连通域切帧、全局统一缩放、脚底对齐、写入 spriteatlas。

图集约定（assets/generated/alpaca_sheet_v1.png，1524×1032，透明底，非规则网格）：
行帧数 6/8/6/6/6，行序 idle / walk / eat / play（跳跃）/ play2（站立微笑）；
无爬行与翻滚行（代码自动回退走路、且会正常睡觉），sleep 复用 idle 前 2 帧（与鲸鱼一致）。
图中唯一碎块是"叼草"帧边缘的草块，按"距主 blob < 60px 吸附"保留进帧；
其余游离噪点（黄/红）通过"只输出格内成员连通域并集像素"自动排除。
所有帧共用同一个缩放比例，避免动作之间体型忽大忽小。
"""
import json
import os
from collections import deque

from PIL import Image

SHEET = 'assets/generated/alpaca_sheet_v1.png'
ATLAS = 'DesktopRanch/Resources/Assets.xcassets/alpaca.spriteatlas'
TARGET = 96
BABY = 64
MARGIN = 0.04
PAD = 2
ALPHA_MIN = 40
AREA_MAIN = 2000
SNAP_DISTANCE = 60

# (动作名, 图集行号)；sleep 复用 idle 前 2 帧
ACTION_ROWS = [
    ('idle', 0), ('walk', 1), ('eat', 2), ('play', 3), ('play2', 4),
]
EXPECTED_COUNTS = [6, 8, 6, 6, 6]


def find_blobs(px, w, h):
    """8 邻接连通域，返回 blobs 与 seen（存 blob 编号，用于成员掩码）。"""
    seen = [[0] * w for _ in range(h)]
    blobs = []
    for y0 in range(h):
        for x0 in range(w):
            if seen[y0][x0] or px[x0, y0][3] <= ALPHA_MIN:
                continue
            bid = len(blobs) + 1
            seen[y0][x0] = bid
            q = deque([(x0, y0)])
            minx, miny, maxx, maxy, area = x0, y0, x0, y0, 0
            while q:
                x, y = q.popleft()
                area += 1
                minx, miny = min(minx, x), min(miny, y)
                maxx, maxy = max(maxx, x), max(maxy, y)
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] > ALPHA_MIN:
                            seen[ny][nx] = bid
                            q.append((nx, ny))
            blobs.append({'box': (minx, miny, maxx, maxy), 'area': area, 'id': bid})
    return blobs, seen


def gap(a_box, b_box):
    ax0, ay0, ax1, ay1 = a_box
    bx0, by0, bx1, by1 = b_box
    dx = max(bx0 - ax1, ax0 - bx1, 0)
    dy = max(by0 - ay1, ay0 - by1, 0)
    return (dx * dx + dy * dy) ** 0.5


def compose(sprite, scale, target=TARGET):
    """按统一比例缩放，水平居中、脚底贴目标画布底部留边。"""
    size = (max(1, round(sprite.width * scale)), max(1, round(sprite.height * scale)))
    sprite = sprite.resize(size, Image.LANCZOS)
    canvas = Image.new('RGBA', (target, target), (0, 0, 0, 0))
    x = (target - size[0]) // 2
    y = target - int(round(target * MARGIN)) - size[1]
    canvas.paste(sprite, (x, y), sprite)
    return canvas


def save(name, im):
    folder = os.path.join(ATLAS, name + '.imageset')
    os.makedirs(folder, exist_ok=True)
    im.save(os.path.join(folder, name + '.png'))
    with open(os.path.join(folder, 'Contents.json'), 'w') as handle:
        json.dump({'images': [{'filename': name + '.png', 'idiom': 'universal'}],
                   'info': {'author': 'xcode', 'version': 1}}, handle, indent=2)


def main():
    sheet = Image.open(SHEET).convert('RGBA')
    w, h = sheet.size
    px = sheet.load()
    blobs, seen = find_blobs(px, w, h)

    main_blobs = [b for b in blobs if b['area'] >= AREA_MAIN]
    small_blobs = [b for b in blobs if b['area'] < AREA_MAIN]

    # 行聚类（主 blob 按 y 重叠）
    rows = []
    for b in sorted(main_blobs, key=lambda b: b['box'][1]):
        miny, maxy = b['box'][1], b['box'][3]
        for row in rows:
            if not (miny > row['maxy'] or maxy < row['miny']):
                row['miny'] = min(row['miny'], miny)
                row['maxy'] = max(row['maxy'], maxy)
                row['cells'].append(b)
                break
        else:
            rows.append({'miny': miny, 'maxy': maxy, 'cells': [b]})
    rows.sort(key=lambda r: r['miny'])
    for row in rows:
        row['cells'].sort(key=lambda b: b['box'][0])

    counts = [len(r['cells']) for r in rows]
    if counts != EXPECTED_COUNTS:
        raise SystemExit(f'行帧数 {counts} 与预期 {EXPECTED_COUNTS} 不符，先人工核对图集')

    # 小碎块吸附（叼草等设计性碎块）；其余丢弃
    assigned = {id(b): [] for r in rows for b in r['cells']}
    dropped = 0
    for b in small_blobs:
        best = None
        for row in rows:
            for cell in row['cells']:
                d = gap(b['box'], cell['box'])
                if d <= SNAP_DISTANCE and (best is None or d < best[0]):
                    best = (d, cell)
        if best:
            assigned[id(best[1])].append(b)
        else:
            dropped += 1
    print(f'main blobs {len(main_blobs)}, small {len(small_blobs)}, dropped {dropped}')

    # 每帧联合 bbox 裁剪 + 成员掩码（只保留格内 blob 像素，游离噪点置透明）
    frames = []
    for row in rows:
        for cell in row['cells']:
            members = [cell] + assigned[id(cell)]
            boxes = [m['box'] for m in members]
            minx = max(0, min(b[0] for b in boxes) - PAD)
            miny = max(0, min(b[1] for b in boxes) - PAD)
            maxx = min(w, max(b[2] for b in boxes) + 1 + PAD)
            maxy = min(h, max(b[3] for b in boxes) + 1 + PAD)
            member_ids = {m['id'] for m in members}
            crop = sheet.crop((minx, miny, maxx, maxy)).copy()
            cpx = crop.load()
            for y in range(crop.height):
                for x in range(crop.width):
                    if cpx[x, y][3] > 0 and seen[miny + y][minx + x] not in member_ids:
                        cpx[x, y] = (0, 0, 0, 0)
            frames.append(crop)

    max_w = max(f.width for f in frames)
    max_h = max(f.height for f in frames)
    scale = min(TARGET * (1 - MARGIN * 2) / max_w, TARGET * (1 - MARGIN * 2) / max_h)

    built = {}
    idle_adults = {}
    idx = 0
    for action, row in ACTION_ROWS:
        for _ in range(len(rows[row]['cells'])):
            adult = compose(frames[idx], scale)
            idx += 1
            i = built.get(action, 0)
            built[action] = i + 1
            if action == 'idle':
                idle_adults[i] = adult
            save(f'alpaca_adult_{action}_{i}', adult)
            save(f'alpaca_baby_{action}_{i}', adult.resize((BABY, BABY), Image.LANCZOS))

    for i in range(2):
        save(f'alpaca_adult_sleep_{i}', idle_adults[i])
        save(f'alpaca_baby_sleep_{i}', idle_adults[i].resize((BABY, BABY), Image.LANCZOS))

    summary = ', '.join(f'{a}×{built[a]}' for a, _ in ACTION_ROWS)
    print(f'alpaca frames rebuilt（scale={scale:.3f}，画布 {TARGET}×{TARGET} / 幼崽 {BABY}×{BABY}）：{summary} + sleep×2')


if __name__ == '__main__':
    main()
