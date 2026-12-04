#!/usr/bin/env python3
"""把大熊猫动作图集切成游戏帧：去白色描边、统一缩放、底部对齐、写入 spriteatlas。

图集约定：8 列 × 7 行，每格 256×256，行顺序为
idle / walk / crawl / roll / play / play2 / 重复的翻滚行（无睡姿，暂不出图）。
所有帧共用同一个缩放比例，避免同一动作内角色大小忽大忽小。
"""
import json
import os
from collections import deque

from PIL import Image

SHEET = 'assets/generated/panda_action_sheet_v2.png'
ATLAS = 'DesktopRanch/Resources/Assets.xcassets/panda.spriteatlas'
COLS = 8
# (动作名, 图集行号)：play2 与 eat 共用"抱竹笋"行；第 7 行与翻滚行重复，没有睡姿可用
ACTION_ROWS = [
    ('idle', 0), ('walk', 1), ('crawl', 2), ('roll', 3),
    ('play', 4), ('play2', 5), ('eat', 5),
]
MARGIN = 0.04


def load_cells():
    sheet = Image.open(SHEET).convert('RGBA')
    width, height = sheet.size
    cell_w, cell_h = width // COLS, height // 7
    return [[sheet.crop((c * cell_w, r * cell_h, (c + 1) * cell_w, (r + 1) * cell_h))
             for c in range(COLS)]
            for r in range(7)]


def strip_white_outline(im):
    """图集背景已是透明；把与透明区连通的近白像素（白色虚线描边/白边）也清掉，
    但保留下被黑边包住的白色肚皮。"""
    im = im.convert('RGBA')
    width, height = im.size
    px = im.load()
    seen = [[False] * width for _ in range(height)]
    queue = deque()

    def near_white(p):
        return (p[3] > 8 and min(p[0], p[1], p[2]) > 225
                and max(p[0], p[1], p[2]) - min(p[0], p[1], p[2]) < 20)

    for y in range(height):
        for x in range(width):
            if px[x, y][3] < 8:
                seen[y][x] = True
                queue.append((x, y))

    while queue:
        x, y = queue.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if nx < 0 or ny < 0 or nx >= width or ny >= height or seen[ny][nx]:
                continue
            seen[ny][nx] = True
            p = px[nx, ny]
            if p[3] < 8:
                queue.append((nx, ny))
            elif near_white(p):
                px[nx, ny] = (0, 0, 0, 0)
                queue.append((nx, ny))
    return im


def compose(cell, bbox, scale, target=96):
    """按统一比例缩放，水平居中、脚底贴目标画布底部留边。"""
    sprite = cell.crop(bbox)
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
    cleaned = [[strip_white_outline(cell) for cell in row] for row in load_cells()]
    boxes = [[im.getbbox() for im in row] for row in cleaned]
    flat = [box for row in boxes for box in row if box]
    max_w = max(box[2] - box[0] for box in flat)
    max_h = max(box[3] - box[1] for box in flat)
    scale = min(96 * (1 - MARGIN * 2) / max_w, 96 * (1 - MARGIN * 2) / max_h)

    for action, row in ACTION_ROWS:
        for i in range(COLS):
            adult = compose(cleaned[row][i], boxes[row][i], scale)
            save(f'panda_adult_{action}_{i}', adult)
            save(f'panda_baby_{action}_{i}', adult.resize((64, 64), Image.LANCZOS))

    print(f'panda frames rebuilt from action sheet（scale={scale:.3f}）')


if __name__ == '__main__':
    main()
