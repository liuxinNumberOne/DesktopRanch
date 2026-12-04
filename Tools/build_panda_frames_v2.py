#!/usr/bin/env python3
"""把大熊猫动作图集 v3 切成游戏帧：连通域切帧、全局统一缩放、脚底对齐、写入 spriteatlas。

图集约定（assets/generated/panda_action_sheet_v3.png，1390×1132，透明底）：
非规则网格，行帧数 6/8/8/6/6/6，用 alpha 连通域按行聚类取帧。
行顺序 idle / walk / crawl / eat / roll / play；play2 与 eat 共用坐吃竹子行。
图集无白色描边残留（诊断：与透明区连通的近白像素仅 10 个），不做去白边处理。
所有帧共用同一个缩放比例，避免动作之间体型忽大忽小。
"""
import json
import os
import shutil
from collections import deque

from PIL import Image

SHEET = 'assets/generated/panda_action_sheet_v3.png'
ATLAS = 'DesktopRanch/Resources/Assets.xcassets/panda.spriteatlas'
TARGET = 96
BABY = 64
MARGIN = 0.04
AREA_MIN = 500          # 小于该面积的连通域视为噪点
ALPHA_MIN = 40          # 连通域判定阈值；bbox 外扩 2px 包住半透明软边
PAD = 2

# (动作名, 图集行号)；play2 复用 eat 行，与上一版一致
ACTION_ROWS = [
    ('idle', 0), ('walk', 1), ('crawl', 2), ('eat', 3), ('roll', 4), ('play', 5),
]
EXPECTED_COUNTS = [6, 8, 8, 6, 6, 6]


def find_frames(sheet):
    """alpha 连通域检测：按 y 重叠聚成行，行内按 x 排序，返回每行 [bbox]。"""
    w, h = sheet.size
    px = sheet.load()
    seen = [[False] * w for _ in range(h)]
    blobs = []
    for y0 in range(h):
        for x0 in range(w):
            if seen[y0][x0] or px[x0, y0][3] <= ALPHA_MIN:
                continue
            seen[y0][x0] = True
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
                            seen[ny][nx] = True
                            q.append((nx, ny))
            if area > AREA_MIN:
                blobs.append((miny, minx, maxx, maxy))

    rows = []
    for miny, minx, maxx, maxy in blobs:
        for row in rows:
            if not (miny > row['maxy'] or maxy < row['miny']):
                row['miny'] = min(row['miny'], miny)
                row['maxy'] = max(row['maxy'], maxy)
                row['boxes'].append((minx, miny, maxx, maxy))
                break
        else:
            rows.append({'miny': miny, 'maxy': maxy, 'boxes': [(minx, miny, maxx, maxy)]})
    rows.sort(key=lambda r: r['miny'])
    return [sorted(r['boxes'], key=lambda b: b[0]) for r in rows]


def crop(sheet, box):
    """bbox 外扩 2px 裁帧，包住半透明软边。"""
    w, h = sheet.size
    return sheet.crop((max(0, box[0] - PAD), max(0, box[1] - PAD),
                       min(w, box[2] + 1 + PAD), min(h, box[3] + 1 + PAD)))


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
    rows = find_frames(sheet)
    counts = [len(r) for r in rows]
    if counts != EXPECTED_COUNTS:
        raise SystemExit(f'行帧数 {counts} 与预期 {EXPECTED_COUNTS} 不符，先人工核对图集')

    frames = {}
    flat = []
    for row in rows:
        for box in row:
            flat.append(box)
            frames.setdefault(len(frames), crop(sheet, box))
    max_w = max(b[2] - b[0] for b in flat)
    max_h = max(b[3] - b[1] for b in flat)
    scale = min(TARGET * (1 - MARGIN * 2) / max_w, TARGET * (1 - MARGIN * 2) / max_h)

    # 重建图集：旧帧（上一版 112 个 imageset）全部清掉，避免残留孤儿帧
    for entry in os.listdir(ATLAS):
        if entry.endswith('.imageset'):
            shutil.rmtree(os.path.join(ATLAS, entry))

    built = {}
    idx = 0
    for action, row in ACTION_ROWS:
        for _ in range(len(rows[row])):
            sprite = frames[idx]
            idx += 1
            adult = compose(sprite, scale)
            i = built.get(action, 0)
            built[action] = i + 1
            save(f'panda_adult_{action}_{i}', adult)
            save(f'panda_baby_{action}_{i}', adult.resize((BABY, BABY), Image.LANCZOS))
        # play2 与 eat 共用坐吃竹子行
        if action == 'eat':
            for i in range(built['eat']):
                eat = Image.open(os.path.join(ATLAS, f'panda_adult_eat_{i}.imageset', f'panda_adult_eat_{i}.png'))
                save(f'panda_adult_play2_{i}', eat)
                save(f'panda_baby_play2_{i}', eat.resize((BABY, BABY), Image.LANCZOS))

    summary = ', '.join(f'{a}×{built[a]}' for a, _ in ACTION_ROWS)
    print(f'panda frames rebuilt（scale={scale:.3f}，画布 {TARGET}×{TARGET} / 幼崽 {BABY}×{BABY}）：{summary} + play2 同 eat')


if __name__ == '__main__':
    main()
