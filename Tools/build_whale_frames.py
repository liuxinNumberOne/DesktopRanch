#!/usr/bin/env python3
"""把鲸鱼（泡泡）动作图集切成游戏帧：按行取联合包围盒、统一缩放、底对齐、写入 spriteatlas。

图集约定：8 列 × 11 行，每格 192×208，透明底（AI 生成设计稿，行内容见《全状态总览》）。
只接入 idle / walk（游动朝右）/ play（挥鳍）/ eat（鳍到嘴边）/ play2（拍鳍）；
朝左、跳跃、委屈、等待、张望各行暂不使用。sleep 复用 idle 前 2 帧，与基础 5 种动物一致。
所有帧共用同一个缩放比例，避免动作之间体型忽大忽小。
"""
import json
import os
from collections import deque

from PIL import Image

SHEET = os.path.expanduser('~/Downloads/泡泡-v2-图集.png')
ATLAS = 'DesktopRanch/Resources/Assets.xcassets/whale.spriteatlas'
COLS = 8
ROW_COUNT = 11
TARGET = 96
MARGIN = 0.04

# (动作名, 图集行号)
ACTION_ROWS = [
    ('idle', 0), ('walk', 1), ('play', 3), ('eat', 7), ('play2', 8),
]


def load_cells():
    sheet = Image.open(SHEET).convert('RGBA')
    width, height = sheet.size
    cell_w, cell_h = width // COLS, height // ROW_COUNT
    return [[sheet.crop((c * cell_w, r * cell_h, (c + 1) * cell_w, (r + 1) * cell_h))
             for c in range(COLS)]
            for r in range(ROW_COUNT)]


def strip_white_outline(im):
    """把与透明区连通的近白像素（白色贴纸描边）清掉；保留下被深色描边包住的浅色肚皮。"""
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


def compose(cell, window, scale, target=TARGET):
    """按统一比例缩放，水平居中、底边贴目标画布底部留边。"""
    sprite = cell.crop(window)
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

    # 每行取所有非空帧的联合包围盒：行内各帧共享同一窗口，保留帧间相对位移（呼吸/摆尾）
    windows = {}
    for action, row in ACTION_ROWS:
        boxes = [box for box in (im.getbbox() for im in cleaned[row]) if box]
        window = (min(b[0] for b in boxes), min(b[1] for b in boxes),
                  max(b[2] for b in boxes), max(b[3] for b in boxes))
        windows[action] = (window, len(boxes))

    max_w = max(w[0][2] - w[0][0] for w in windows.values())
    max_h = max(w[0][3] - w[0][1] for w in windows.values())
    scale = min(TARGET * (1 - MARGIN * 2) / max_w, TARGET * (1 - MARGIN * 2) / max_h)

    idle_adults = {}
    for action, row in ACTION_ROWS:
        window, count = windows[action]
        for i in range(count):
            adult = compose(cleaned[row][i], window, scale)
            if action == 'idle':
                idle_adults[i] = adult
            save(f'whale_adult_{action}_{i}', adult)
            save(f'whale_baby_{action}_{i}', adult.resize((64, 64), Image.LANCZOS))

    for i in range(2):
        save(f'whale_adult_sleep_{i}', idle_adults[i])
        save(f'whale_baby_sleep_{i}', idle_adults[i].resize((64, 64), Image.LANCZOS))

    summary = ', '.join(f'{action}×{count}' for action, (_, count) in windows.items())
    print(f'whale frames built（scale={scale:.3f}，画布 {TARGET}×{TARGET} / 幼崽 64×64）：{summary} + sleep×2')


if __name__ == '__main__':
    main()
