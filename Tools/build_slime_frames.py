#!/usr/bin/env python3
"""把两张史莱姆动作图集切成游戏帧：低透明度残渣清理、按行取联合包围盒、统一缩放、写入 spriteatlas。

源图（用户提供，8 列 × 5 行，格约 190.5×206.4，含极淡网格线与青色噪点）：
  - exec-6780885e → slime.spriteatlas（普通品质 1～4 星）
  - exec-76387ae9 → slime.spriteatlas 的 _rainbow 变体帧（彩色 5 星专属皮肤）
行序均为 idle / walk(朝右) / eat / play / play2；sleep 由游戏复用 idle 前 2 帧，幼崽帧由成年帧缩放。
两张图共用同一个缩放比例，保证两种皮肤的史莱姆在屏上一样大。
"""
import json
import os

from PIL import Image

# (图集, 文件名后缀, 源图)；彩色变体按 ARCHITECTURE 约定加 _rainbow 后缀、与普通帧同放 slime.spriteatlas
SHEETS = [
    ('slime', '', os.path.expanduser('~/Downloads/exec-6780885e-f0c3-40f9-bcc6-2d3d58a5903f.png')),
    ('slime', '_rainbow', os.path.expanduser('~/Downloads/exec-76387ae9-3bd3-4e08-bef3-1af6f8aa01e1.png')),
]
OUT_ROOT = 'DesktopRanch/Resources/Assets.xcassets'
COLS, ROWS = 8, 5
# (动作名, 图集行号)
ACTION_ROWS = [('idle', 0), ('walk', 1), ('eat', 2), ('play', 3), ('play2', 4)]
TARGET, BABY_TARGET = 96, 64
BOTTOM_MARGIN = 0.03
FIT_WIDTH = 94  # 全局缩放按两图最大行窗口的宽算，左右各留 1px


def load_cells(path):
    sheet = Image.open(path).convert('RGBA')
    width, height = sheet.size
    cell_w, cell_h = width / COLS, height / ROWS
    cells = [[sheet.crop((round(c * cell_w), round(r * cell_h),
                          round((c + 1) * cell_w), round((r + 1) * cell_h)))
              for c in range(COLS)]
             for r in range(ROWS)]
    # 图集底子带极淡的网格线与青色噪点（alpha < 60），史莱姆本体与抗锯齿边都 ≥ 60，直接截断
    for row in cells:
        for cell in row:
            px = cell.load()
            for y in range(cell.height):
                for x in range(cell.width):
                    if px[x, y][3] < 60:
                        px[x, y] = (0, 0, 0, 0)
    return cells


def save(atlas, name, im):
    folder = os.path.join(OUT_ROOT, f'{atlas}.spriteatlas', name + '.imageset')
    os.makedirs(folder, exist_ok=True)
    im.save(os.path.join(folder, name + '.png'))
    with open(os.path.join(folder, 'Contents.json'), 'w') as handle:
        json.dump({'images': [{'filename': name + '.png', 'idiom': 'universal'}],
                   'info': {'author': 'xcode', 'version': 1}}, handle, indent=2)


def main():
    all_cells = {suffix: load_cells(path) for _, suffix, path in SHEETS}

    # 每行取非空帧的联合包围盒（行内共享窗口，保留帧间相对位移）
    windows = {}
    for suffix, cells in all_cells.items():
        for action, r in ACTION_ROWS:
            boxes = [box for box in (cell.getbbox() for cell in cells[r]) if box]
            windows[(suffix, action)] = (
                (min(b[0] for b in boxes), min(b[1] for b in boxes),
                 max(b[2] for b in boxes), max(b[3] for b in boxes)), len(boxes))

    max_w = max(w[0][2] - w[0][0] for w in windows.values())
    max_h = max(w[0][3] - w[0][1] for w in windows.values())
    scale = min(FIT_WIDTH / max_w, (TARGET * (1 - BOTTOM_MARGIN * 2)) / max_h)

    for suffix, cells in all_cells.items():
        for action, r in ACTION_ROWS:
            (x0, y0, x1, y1), count = windows[(suffix, action)]
            window = (x0, y0, x1, y1)
            for i in range(count):
                sprite = cells[r][i].crop(window)
                size = (max(1, round(sprite.width * scale)), max(1, round(sprite.height * scale)))
                sprite = sprite.resize(size, Image.LANCZOS)
                canvas = Image.new('RGBA', (TARGET, TARGET), (0, 0, 0, 0))
                canvas.paste(sprite, ((TARGET - size[0]) // 2,
                                      TARGET - round(TARGET * BOTTOM_MARGIN) - size[1]), sprite)
                save('slime', f'slime_adult_{action}_{i}{suffix}', canvas)
                save('slime', f'slime_baby_{action}_{i}{suffix}', canvas.resize((BABY_TARGET, BABY_TARGET), Image.LANCZOS))

    summary = ', '.join(f'{suffix or "normal"}: ' + '/'.join(f'{a}×{windows[(suffix, a)][1]}' for a, _ in ACTION_ROWS)
                        for _, suffix, _ in SHEETS)
    print(f'slime frames built（scale={scale:.3f}，画布 {TARGET} / 幼崽 {BABY_TARGET}）：{summary}')


if __name__ == '__main__':
    main()
