#!/usr/bin/env python3
"""把鹦鹉动作图集切成游戏帧：连通域分割 + 低透明度残渣清理 + 统一窗口合成。

源图（用户提供，ChatGPT 生成，1524×1032，名义 8 列 × 5 行）有两个特点：
  - AI 放大留下的彩色通道错位残渣（纯色红/黄/绿/青/蓝 + 灰雾），全部 alpha < 60，直接截断；
  - 鸟画得比名义格子大、左右越界但不互相接触——固定网格切会切进邻居，
    必须按整行连通域找鸟（面积阈值滤尘点），按质心从左到右定帧序。
行序：idle / fly(扇翅飞行，朝右) / eat / play / play2；sleep 由游戏复用 idle 帧，幼崽帧由成年帧缩放。
合成时每帧用统一大小的窗口、以鸟的脚底为锚（脚踩窗口底边、水平按质心居中），
帧间身体位移保留、脚底贴地线一致。
"""
import json
import os
from collections import deque

from PIL import Image

SHEET = os.path.expanduser('~/Downloads/ChatGPT 图像 2026年10月31日 02_13_05.png')
ATLAS = 'DesktopRanch/Resources/Assets.xcassets/parrot.spriteatlas'
ROWS = 5
# (动作名, 图集行号, 期望帧数)：飞行动物的移动帧叫 fly，引擎对 movement=fly 的物种优先取它
ACTION_ROWS = [('idle', 0, 6), ('fly', 1, 8), ('eat', 2, 6), ('play', 3, 6), ('play2', 4, 6)]
TARGET, BABY_TARGET = 96, 64
BOTTOM_MARGIN = 0.03
FIT_WIDTH = 94
MIN_COMPONENT_AREA = 500  # 小于此面积的连通块按尘点丢弃


def load_clean_strips():
    sheet = Image.open(SHEET).convert('RGBA')
    width, height = sheet.size
    strip_h = height / ROWS
    strips = []
    for r in range(ROWS):
        strip = sheet.crop((0, round(r * strip_h), width, round((r + 1) * strip_h)))
        px = strip.load()
        for y in range(strip.height):
            for x in range(strip.width):
                if px[x, y][3] < 60:
                    px[x, y] = (0, 0, 0, 0)
        strips.append(strip)
    return strips


def components_of(strip):
    """8 连通域（alpha ≥ 60），返回 [(area, bbox, pixels)]，按面积降序。"""
    px = strip.load()
    w, h = strip.size
    seen = [[False] * w for _ in range(h)]
    comps = []
    for y0 in range(h):
        for x0 in range(w):
            if seen[y0][x0] or px[x0, y0][3] < 60:
                continue
            q = deque([(x0, y0)])
            seen[y0][x0] = True
            pixels = []
            minX, maxX, minY, maxY = x0, x0, y0, y0
            while q:
                x, y = q.popleft()
                pixels.append((x, y))
                minX, maxX = min(minX, x), max(maxX, x)
                minY, maxY = min(minY, y), max(maxY, y)
                for nx, ny in ((x+1, y), (x-1, y), (x, y+1), (x, y-1),
                               (x+1, y+1), (x-1, y-1), (x+1, y-1), (x-1, y+1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] >= 60:
                        seen[ny][nx] = True
                        q.append((nx, ny))
            comps.append((len(pixels), (minX, minY, maxX, maxY), pixels))
    comps.sort(key=lambda c: -c[0])
    return comps


def main():
    strips = load_clean_strips()

    # 每行取大组件，按质心 x 从左到右定帧序；帧 = 只保留本组件像素的整条 strip
    frames = {}  # action -> [(pixels, bbox)]
    for action, r, expected in ACTION_ROWS:
        comps = [c for c in components_of(strips[r]) if c[0] >= MIN_COMPONENT_AREA]
        if len(comps) != expected:
            raise SystemExit(f'{action} 行连通块数 {len(comps)} != 期望 {expected}，需人工检查')
        comps.sort(key=lambda c: (c[1][0] + c[1][2]) / 2)
        frames[action] = comps

    all_boxes = [c[1] for cs in frames.values() for c in cs]
    max_w = max(b[2] - b[0] + 1 for b in all_boxes)
    max_h = max(b[3] - b[1] + 1 for b in all_boxes)
    scale = min(FIT_WIDTH / max_w, (TARGET * (1 - BOTTOM_MARGIN * 2)) / max_h)

    idle_box = frames['idle'][0][1]
    for action, r, _ in ACTION_ROWS:
        strip = strips[r]
        for i, (area, bbox, pixels) in enumerate(frames[action]):
            minX, minY, maxX, maxY = bbox
            cx = (minX + maxX) / 2
            bottom = maxY + 1
            x0 = min(max(round(cx - max_w / 2), 0), strip.width - max_w)
            y0 = max(bottom - max_h, 0)
            window = Image.new('RGBA', (max_w, max_h), (0, 0, 0, 0))
            wpx = window.load()
            spx = strip.load()
            for x, y in pixels:
                wx, wy = x - x0, y - y0
                if 0 <= wx < max_w and 0 <= wy < max_h:
                    wpx[wx, wy] = spx[x, y]
            size = (max(1, round(max_w * scale)), max(1, round(max_h * scale)))
            sprite = window.resize(size, Image.LANCZOS)
            canvas = Image.new('RGBA', (TARGET, TARGET), (0, 0, 0, 0))
            canvas.paste(sprite, ((TARGET - size[0]) // 2,
                                  TARGET - round(TARGET * BOTTOM_MARGIN) - size[1]), sprite)
            save(f'parrot_adult_{action}_{i}', canvas)
            save(f'parrot_baby_{action}_{i}', canvas.resize((BABY_TARGET, BABY_TARGET), Image.LANCZOS))

    idle_w = idle_box[2] - idle_box[0] + 1
    print(f'parrot frames built（scale={scale:.3f}，窗口 {max_w}×{max_h}，画布 {TARGET} / 幼崽 {BABY_TARGET}）：'
          + '/'.join(f'{a}×{len(frames[a])}' for a, _, _ in ACTION_ROWS))
    print(f'idle 鸟宽 {idle_w}px → 画布内 {idle_w * scale:.0f}px（占 {idle_w * scale / TARGET:.0%}），'
          f'保持原视觉大小建议 pixels ≈ {round(34 / 3 / (idle_w * scale / TARGET))}')


def save(name, im):
    folder = os.path.join(ATLAS, name + '.imageset')
    os.makedirs(folder, exist_ok=True)
    im.save(os.path.join(folder, name + '.png'))
    with open(os.path.join(folder, 'Contents.json'), 'w') as handle:
        json.dump({'images': [{'filename': name + '.png', 'idiom': 'universal'}],
                   'info': {'author': 'xcode', 'version': 1}}, handle, indent=2)


if __name__ == '__main__':
    main()
