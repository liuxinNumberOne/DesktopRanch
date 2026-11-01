#!/usr/bin/env python3
"""把 UI 物件图集切成游戏素材：锈红噪点过滤、按行聚类取格、写入 ui.spriteatlas。

图集约定（assets/generated/ui_sheet_v1.png，1374×1145，透明底，非规则网格）：
6 列 × 5 行 = 30 格，行序：
  行1 农场小屋/路灯/草丛×4；行2 小花/木栅栏/路牌/蜂巢/布谷屋/立式扫帚；
  行3 金币/便便/药瓶/胡萝卜/苜蓿/苹果；行4 蜂蜜蛋糕/钱袋/爪印/扳手/蜜蜂×2；
  行5 扫帚动画帧×4。
图集带锈红色"出血"噪点：只按颜色清噪会误伤素材红部件（屋顶/苹果/药水/扫帚绳），
因此噪点清理按"空间归属"做——格内成员 blob 的并集像素才输出，游离碎块与
锈红色碎块（不吸附进任何格）自动丢弃；爪印脚趾、扫帚扬尘这类设计性小碎块
按"非锈红 + 距主 blob < 50px"吸附保留。

入库尺寸策略：house/lamp/grass 原比例；装饰/设施/小图标 pad 成方形
（地面元素底对齐、小图标居中）；蜜蜂 2 帧、扫帚 4 帧各自统一画布底对齐，
避免 SKAction.animate 关闭 resize 时帧间拉伸。
"""
import json
import os
from collections import deque

from PIL import Image

SHEET = 'assets/generated/ui_sheet_v1.png'
ATLAS = 'DesktopRanch/Resources/Assets.xcassets/ui.spriteatlas'
AREA_MAIN = 2000        # 主 blob 面积下限（爪印脚趾 ~1900 例外，靠吸附保留）
SNAP_DISTANCE = 50      # 小碎块吸附进格的最大距离（px）
PAD = 2

# (名字, 行, 列, 入库方式)；ground=方形底对齐，center=方形居中，asis=原比例，united=组内统一画布底对齐
LAYOUT = [
    # 行 1
    ('house', 0, 0, 'asis'), ('lamp', 0, 1, 'asis'),
    ('grass_0', 0, 2, 'asis'), ('grass_1', 0, 3, 'asis'),
    ('grass_2', 0, 4, 'asis'), ('grass_3', 0, 5, 'asis'),
    # 行 2
    ('decor_flower', 1, 0, 'ground'), ('decor_fence', 1, 1, 'ground'),
    ('decor_sign', 1, 2, 'ground'), ('facility_beehive', 1, 3, 'ground'),
    ('facility_cuckoo', 1, 4, 'ground'), ('facility_broom', 1, 5, 'ground'),
    # 行 3
    ('coin', 2, 0, 'center'), ('poop', 2, 1, 'center'), ('medicine', 2, 2, 'center'),
    ('food_carrot', 2, 3, 'center'), ('food_alfalfa', 2, 4, 'center'), ('food_apple', 2, 5, 'center'),
    # 行 4
    ('food_honey_cake', 3, 0, 'center'), ('icon_shop', 3, 1, 'center'),
    ('icon_pasture', 3, 2, 'center'), ('icon_settings', 3, 3, 'center'),
    ('bee_fly_0', 3, 4, 'united'), ('bee_fly_1', 3, 5, 'united'),
    # 行 5
    ('broom_walk_0', 4, 0, 'united'), ('broom_walk_1', 4, 1, 'united'),
    ('broom_walk_2', 4, 2, 'united'), ('broom_walk_3', 4, 3, 'united'),
]
EXPECTED_ROW_COUNTS = [6, 6, 6, 6, 4]


def is_rust_noise(p):
    """锈红噪点（约 190,60,10）；素材橙/黄棕 G 更高，不命中。"""
    r, g, b, a = p
    return a > 40 and r >= 140 and g <= 105 and r - g >= 60 and b <= g + 30


def find_blobs(px, w, h):
    """8 邻接连通域，返回 [(minx,miny,maxx,maxy,area,is_rust)]；seen 存 blob 编号。"""
    seen = [[0] * w for _ in range(h)]
    blobs = []
    for y0 in range(h):
        for x0 in range(w):
            if seen[y0][x0] or px[x0, y0][3] <= 40:
                continue
            bid = len(blobs) + 1
            seen[y0][x0] = bid
            q = deque([(x0, y0)])
            minx, miny, maxx, maxy, area, rust = x0, y0, x0, y0, 0, 0
            while q:
                x, y = q.popleft()
                area += 1
                if is_rust_noise(px[x, y]):
                    rust += 1
                minx, miny = min(minx, x), min(miny, y)
                maxx, maxy = max(maxx, x), max(maxy, y)
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] > 40:
                            seen[ny][nx] = bid
                            q.append((nx, ny))
            blobs.append({'box': (minx, miny, maxx, maxy), 'area': area, 'rust': rust, 'id': bid})
    return blobs, seen


def gap(a_box, b_box):
    """两 bbox 的欧氏间距（重叠为 0）。"""
    ax0, ay0, ax1, ay1 = a_box
    bx0, by0, bx1, by1 = b_box
    dx = max(bx0 - ax1, ax0 - bx1, 0)
    dy = max(by0 - ay1, ay0 - by1, 0)
    return (dx * dx + dy * dy) ** 0.5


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
    if counts != EXPECTED_ROW_COUNTS:
        raise SystemExit(f'行格数 {counts} 与预期 {EXPECTED_ROW_COUNTS} 不符，先人工核对图集')

    # 小碎块吸附：非锈红主导 + 距某主 blob 足够近；其余（游离噪点）丢弃
    assigned = {id(b): [] for r in rows for b in r['cells']}
    dropped = 0
    for b in small_blobs:
        if b['rust'] > b['area'] * 0.3:
            dropped += 1
            continue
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

    # 每格联合 bbox + 成员像素掩码
    frames = {}
    for name, row_i, col_i, mode in LAYOUT:
        cell = rows[row_i]['cells'][col_i]
        members = [cell] + assigned[id(cell)]
        boxes = [m['box'] for m in members]
        minx = max(0, min(b[0] for b in boxes) - PAD)
        miny = max(0, min(b[1] for b in boxes) - PAD)
        maxx = min(w, max(b[2] for b in boxes) + 1 + PAD)
        maxy = min(h, max(b[3] for b in boxes) + 1 + PAD)
        member_ids = {m['id'] for m in members}
        crop = sheet.crop((minx, miny, maxx, maxy)).copy()
        cpx = crop.load()
        cw, ch = crop.size
        # 只保留格内成员 blob 的像素：bbox 内的游离噪点置透明
        for y in range(ch):
            for x in range(cw):
                if cpx[x, y][3] > 0 and seen[miny + y][minx + x] not in member_ids:
                    cpx[x, y] = (0, 0, 0, 0)
        frames[name] = (crop, mode)

    # united 组内统一画布（底对齐），避免动画帧比例不一致被拉伸
    for group in [('bee_fly_0', 'bee_fly_1'), ('broom_walk_0', 'broom_walk_1', 'broom_walk_2', 'broom_walk_3')]:
        gw = max(frames[n][0].width for n in group)
        gh = max(frames[n][0].height for n in group)
        for n in group:
            im, _ = frames[n]
            canvas = Image.new('RGBA', (gw, gh), (0, 0, 0, 0))
            canvas.paste(im, ((gw - im.width) // 2, gh - im.height), im)
            frames[n] = (canvas, 'united')

    for name, _, _, mode in LAYOUT:
        im, m = frames[name]
        if m in ('ground', 'center'):
            side = max(im.width, im.height)
            canvas = Image.new('RGBA', (side, side), (0, 0, 0, 0))
            x = (side - im.width) // 2
            y = side - im.height if m == 'ground' else (side - im.height) // 2
            canvas.paste(im, (x, y), im)
            im = canvas
        folder = os.path.join(ATLAS, name + '.imageset')
        os.makedirs(folder, exist_ok=True)
        im.save(os.path.join(folder, name + '.png'))
        with open(os.path.join(folder, 'Contents.json'), 'w') as handle:
            json.dump({'images': [{'filename': name + '.png', 'idiom': 'universal'}],
                       'info': {'author': 'xcode', 'version': 1}}, handle, indent=2)
        print(f'{name}: {im.width}x{im.height} ({mode})')


if __name__ == '__main__':
    main()
