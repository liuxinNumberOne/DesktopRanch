#!/usr/bin/env python3
"""从用户提供的牧场素材图里切出小竹林 / 大竹林 / 枯树蜂巢，替换 decor 与 facility 贴图。

源图（1524 系列生成器，1374×1145）所有素材边缘都有一圈 AI 生成的"红色晕"鬼影。
晕与枯树的树皮同为暖色（树皮色相 25~35°，晕 10~22°），按色相一刀切会吃掉树冠；
因此用"从透明背景出发的限深洪泛"清除：晕是贴着轮廓的薄环，从透明区沿红色系像素
向内扩散最多 HALO_DEPTH 像素即正好吃完，树皮深处的红色够不到。另做 alpha < 60 灰雾截断。
三个素材在整图里互不接触，按预期 bbox 的重叠匹配连通域，内容底边贴画布底留 2%。
"""
import json
import os
from collections import deque

from PIL import Image
import colorsys

SHEET = os.path.expanduser('~/Downloads/exec-3c81adc1-0b1b-4d09-a58f-c29cbde5af3c.png')
UI = 'DesktopRanch/Resources/Assets.xcassets/ui.spriteatlas'
CANVAS = 224
CONTENT_RATIO = 0.94
BOTTOM_MARGIN = 0.02
HALO_DEPTH = 10          # 红晕从背景向内的最大侵蚀深度
RED_HUE = (5, 30)        # 视为"红色系"的色相范围（含 330~360 环段）
RED_SAT_MIN = 0.45
MIN_AREA = 2000

# 目标 → (预期 bbox（清理前连通域范围）, 输出文件)
TARGETS = {
    'decor_fence':      ((249, 310, 449, 483), '小竹林'),
    'decor_sign':       ((483, 260, 697, 486), '大竹林'),
    'facility_beehive': ((691, 265, 938, 496), '枯树蜂巢'),
}


def is_reddish(px, x, y):
    r, g, b, a = px[x, y]
    if a < 60:
        return False
    hh, ss, _ = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    deg = hh * 360
    return ss >= RED_SAT_MIN and (RED_HUE[0] <= deg <= RED_HUE[1] or deg >= 360 - RED_HUE[0])


def remove_halo(crop):
    """从透明边缘向内沿红色系像素做限深洪泛，移除红晕。"""
    px = crop.load()
    w, h = crop.size
    queue = deque()
    depth = {}
    for y in range(h):
        for x in range(w):
            if px[x, y][3] < 60:
                for nx, ny in ((x+1, y), (x-1, y), (x, y+1), (x, y-1)):
                    if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in depth and is_reddish(px, nx, ny):
                        depth[(nx, ny)] = 1
                        queue.append((nx, ny))
    while queue:
        x, y = queue.popleft()
        d = depth[(x, y)]
        if d >= HALO_DEPTH:
            continue
        for nx, ny in ((x+1, y), (x-1, y), (x, y+1), (x, y-1)):
            if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in depth and is_reddish(px, nx, ny):
                depth[(nx, ny)] = d + 1
                queue.append((nx, ny))
    for (x, y) in depth:
        px[x, y] = (0, 0, 0, 0)
    # 灰雾截断
    for y in range(h):
        for x in range(w):
            if px[x, y][3] < 60:
                px[x, y] = (0, 0, 0, 0)
    return crop


def components_of(crop):
    px = crop.load()
    w, h = crop.size
    seen = [[False] * w for _ in range(h)]
    comps = []
    for y0 in range(h):
        for x0 in range(w):
            if seen[y0][x0] or px[x0, y0][3] < 60:
                continue
            q = deque([(x0, y0)])
            seen[y0][x0] = True
            minX, maxX, minY, maxY, area = x0, x0, y0, y0, 0
            while q:
                x, y = q.popleft()
                area += 1
                minX, maxX = min(minX, x), max(maxX, x)
                minY, maxY = min(minY, y), max(maxY, y)
                for nx, ny in ((x+1, y), (x-1, y), (x, y+1), (x, y-1),
                               (x+1, y+1), (x-1, y-1), (x+1, y-1), (x-1, y+1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] >= 60:
                        seen[ny][nx] = True
                        q.append((nx, ny))
            if area >= MIN_AREA:
                comps.append((area, (minX, minY, maxX, maxY)))
    return comps


def save(name, im):
    im.save(os.path.join(UI, name + '.imageset', name + '.png'))


def main():
    sheet = Image.open(SHEET).convert('RGBA')
    for name, (expected, label) in TARGETS.items():
        pad = 48
        cx0 = max(expected[0] - pad, 0)
        cy0 = max(expected[1] - pad, 0)
        crop = remove_halo(sheet.crop((cx0, cy0, expected[2] + pad, expected[3] + pad)))

        # 取与预期 bbox 重叠最大的组件（清理后应为完整主体）
        comps = components_of(crop)
        if not comps:
            raise SystemExit(f'{label}: 清理后没有可用连通块')

        def overlap(c):
            bx0, by0, bx1, by1 = c[1]
            ex0, ey0, ex1, ey1 = expected
            ix = max(0, min(bx1, ex1 - cx0) - max(bx0, ex0 - cx0))
            iy = max(0, min(by1, ey1 - cy0) - max(by0, ey0 - cy0))
            return ix * iy

        area, (x0, y0, x1, y1) = max(comps, key=overlap)
        sprite = crop.crop((x0, y0, x1 + 1, y1 + 1))
        scale = min(CANVAS * CONTENT_RATIO / sprite.width, CANVAS * CONTENT_RATIO / sprite.height)
        size = (max(1, round(sprite.width * scale)), max(1, round(sprite.height * scale)))
        sprite = sprite.resize(size, Image.LANCZOS)
        canvas = Image.new('RGBA', (CANVAS, CANVAS), (0, 0, 0, 0))
        canvas.paste(sprite, ((CANVAS - size[0]) // 2, CANVAS - round(CANVAS * BOTTOM_MARGIN) - size[1]), sprite)
        save(name, canvas)
        print(f'{label} → {name}: 组件 {area}px，内容 {sprite.width}×{sprite.height}（占画布 {sprite.width/CANVAS:.0%}×{sprite.height/CANVAS:.0%}）')


if __name__ == '__main__':
    main()
