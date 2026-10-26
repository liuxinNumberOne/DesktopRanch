#!/usr/bin/env python3
"""自绘鹦鹉飞行帧（像素画，4 帧扇翅循环），写入 parrot.spriteatlas。

配色沿用 parrot 现有素材：浅绿身体、深绿翅膀、暗红尾羽、米色喙、深色描边。
帧序：翅膀上举 → 平移 → 下压 → 平移（循环播放就是扇翅）。
成年帧 12×12；幼崽 9×9 由成年帧最近邻缩放到 9×9（保持同一套像素配色）。
"""
import json
import os

from PIL import Image

ATLAS = 'DesktopRanch/Resources/Assets.xcassets/parrot.spriteatlas'
W = H = 12
MARGIN = 0

OUTLINE = (45, 17, 41, 255)
BODY = (156, 182, 86, 255)
BODY_SHADE = (135, 166, 77, 255)
WING = (86, 101, 65, 255)
TAIL = (134, 53, 59, 255)
BEAK = (224, 202, 129, 255)
WHITE = (255, 255, 255, 255)


def ellipse(cx, cy, rx, ry):
    return lambda x, y: ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1


def polygon(points):
    def inside(x, y):
        px, py = x + 0.5, y + 0.5
        hit = False
        j = len(points) - 1
        for i in range(len(points)):
            xi, yi = points[i]
            xj, yj = points[j]
            if ((yi > py) != (yj > py)) and (px < (xj - xi) * (py - yi) / (yj - yi) + xi):
                hit = not hit
            j = i
        return hit
    return inside


def shapes(frame):
    body = ellipse(5.4, 7.6, 3.2, 2.4)
    head = ellipse(8.4, 4.6, 2.0, 1.8)
    beak = polygon([(10.2, 4.2), (11.9, 4.9), (10.2, 5.6)])
    tail = polygon([(2.6, 5.8), (0.0, 3.9), (0.2, 8.3), (2.8, 8.2)])
    if frame == 'up':
        wing = polygon([(3.2, 6.2), (3.8, 1.0), (5.2, 0.6), (7.0, 2.2), (7.2, 5.8)])
    elif frame == 'mid1':
        wing = polygon([(3.2, 6.4), (0.6, 5.2), (1.4, 7.4), (3.8, 7.6)])
    elif frame == 'down':
        wing = polygon([(3.2, 8.4), (3.8, 11.6), (5.6, 11.8), (7.0, 10.0), (7.2, 8.4)])
    else:
        wing = polygon([(3.2, 7.6), (0.6, 8.8), (1.6, 10.6), (3.8, 9.8)])
    return body, head, beak, tail, wing


def render(frame):
    body, head, beak, tail, wing = shapes(frame)
    mask = [[False] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if body(x, y) or head(x, y) or beak(x, y) or tail(x, y) or wing(x, y):
                mask[y][x] = True

    outline = [[False] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            if mask[y][x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and mask[ny][nx]:
                    outline[y][x] = True

    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if outline[y][x]:
                px[x, y] = OUTLINE
            elif mask[y][x]:
                if wing(x, y):
                    px[x, y] = WING
                elif beak(x, y):
                    px[x, y] = BEAK
                elif tail(x, y):
                    px[x, y] = TAIL
                else:
                    px[x, y] = BODY

    # 脖子与头部交界压一像素深绿，让头和身体分开
    for x, y in [(7, 3), (7, 4), (7, 5), (8, 6)]:
        if 0 <= x < W and 0 <= y < H and mask[y][x] and not wing(x, y):
            px[x, y] = BODY_SHADE
    # 眼睛与腮红
    for x, y, color in [(8, 3, WHITE), (9, 3, OUTLINE), (8, 2, BODY_SHADE)]:
        if 0 <= x < W and 0 <= y < H and mask[y][x] and not wing(x, y):
            px[x, y] = color
    if mask[4][8]:
        px[8, 4] = TAIL
    # 收起的脚
    for x in (5, 6):
        if mask[9][x]:
            px[x, 9] = OUTLINE
    return im


def save(name, im):
    folder = os.path.join(ATLAS, name + '.imageset')
    os.makedirs(folder, exist_ok=True)
    im.save(os.path.join(folder, name + '.png'))
    with open(os.path.join(folder, 'Contents.json'), 'w') as handle:
        json.dump({'images': [{'filename': name + '.png', 'idiom': 'universal'}],
                   'info': {'author': 'xcode', 'version': 1}}, handle, indent=2)


def main():
    for index, frame in enumerate(['up', 'mid1', 'down', 'mid2']):
        adult = render(frame)
        save(f'parrot_adult_fly_{index}', adult)
        save(f'parrot_baby_fly_{index}', adult.resize((9, 9), Image.NEAREST))
    print('parrot fly frames built')


if __name__ == '__main__':
    main()
