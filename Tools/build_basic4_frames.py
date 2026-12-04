#!/usr/bin/env python3
"""把四张基础动物重绘图集（兔/猫/狐/龟，平滑手绘风）切成游戏帧：连通域切帧、
碎块吸附、全局统一缩放、脚底对齐，写入各自 spriteatlas。

源图（用户提供，AI 整图集，名义 8 列 × 5 行，帧越界格线最多约 25px，不能按格切）：
  - assets/generated/fox_action_sheet_v2.png（白狐）
  - assets/generated/rabbit_action_sheet_v2.png（白兔）
  - assets/generated/cat_action_sheet_v2.png（橘猫）
  - assets/generated/turtle_action_sheet_v2.png（绿龟）
行序均为 idle / walk / eat / play / sleep，帧数 6/8/6/6/6。
乌龟 play 行的叶子悬在龟身上方、与龟身分离（约 750px 小碎块），按距离吸附回帧；
更小的尘埃（<250px）直接丢弃。猫 play 行相邻帧 x 区间真重叠，禁用任何按 x 合并。
图集 alpha 干净（预览可见的白边/红黄镶边均为 alpha≤19 的不可见噪点，切帧前清零）。
旧版 16px 像素帧全量替换；画风切换为 96px 画布 + art:"smooth"（balance.json5 四条同步加），
与鹦鹉/熊猫/史莱姆/鲸鱼同一管线。同种所有帧共用同一缩放比例，避免动作间体型忽大忽小。
"""
import json
import os
import shutil
from collections import deque

from PIL import Image

SHEETS = [
    ('fox', 'assets/generated/fox_action_sheet_v2.png'),
    ('rabbit', 'assets/generated/rabbit_action_sheet_v2.png'),
    ('cat', 'assets/generated/cat_action_sheet_v2.png'),
    ('turtle', 'assets/generated/turtle_action_sheet_v2.png'),
]
OUT_ROOT = 'DesktopRanch/Resources/Assets.xcassets'
TARGET = 96
BABY = 64
MARGIN = 0.04
PAD = 2
ALPHA_MIN = 40          # 连通域判定阈值
ALPHA_CUT = 20          # 低于该 alpha 的噪点（白边/红黄镶边残渣）清零
AREA_MAIN = 2000        # 主连通域面积下限，小于者为碎块走吸附
AREA_SNAP_MIN = 250     # 碎块吸附的面积下限（乌龟悬空叶子约 750）；更小的视为尘埃丢弃
SNAP_DISTANCE = 80      # 碎块距主 blob 的最大吸附距离
ACTION_ROWS = [('idle', 0), ('walk', 1), ('eat', 2), ('play', 3), ('sleep', 4)]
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


def save(atlas_dir, name, im):
    folder = os.path.join(atlas_dir, name + '.imageset')
    os.makedirs(folder, exist_ok=True)
    im.save(os.path.join(folder, name + '.png'))
    with open(os.path.join(folder, 'Contents.json'), 'w') as handle:
        json.dump({'images': [{'filename': name + '.png', 'idiom': 'universal'}],
                   'info': {'author': 'xcode', 'version': 1}}, handle, indent=2)


def build(species, sheet_path):
    sheet = Image.open(sheet_path).convert('RGBA')
    w, h = sheet.size
    # 低 alpha 噪点清零（预览器忽略 alpha 才显形的白边/红黄镶边，游戏合成不可见但要除根）
    alpha = sheet.getchannel('A').point(lambda v: 0 if v < ALPHA_CUT else v)
    sheet.putalpha(alpha)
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
        raise SystemExit(f'{species}: 行帧数 {counts} 与预期 {EXPECTED_COUNTS} 不符，先人工核对图集')

    # 小碎块吸附（乌龟悬空叶子等设计性碎块）；尘埃直接丢弃
    cells = [c for row in rows for c in row['cells']]
    assigned = {id(c): [] for c in cells}
    dropped = 0
    for b in small_blobs:
        if b['area'] < AREA_SNAP_MIN:
            dropped += 1
            continue
        best = None
        for cell in cells:
            d = gap(b['box'], cell['box'])
            if d <= SNAP_DISTANCE and (best is None or d < best[0]):
                best = (d, cell)
        if best:
            assigned[id(best[1])].append(b)
        else:
            dropped += 1

    # 每帧联合 bbox 裁剪 + 成员掩码（只保留成员连通域像素，游离噪点置透明）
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

    # 重建图集：旧帧全部清掉，避免帧数变化后残留孤儿帧
    atlas_dir = os.path.join(OUT_ROOT, f'{species}.spriteatlas')
    for entry in os.listdir(atlas_dir):
        if entry.endswith('.imageset'):
            shutil.rmtree(os.path.join(atlas_dir, entry))

    built = {}
    idx = 0
    for action, row in ACTION_ROWS:
        for _ in range(len(rows[row]['cells'])):
            adult = compose(frames[idx], scale)
            idx += 1
            i = built.get(action, 0)
            built[action] = i + 1
            save(atlas_dir, f'{species}_adult_{action}_{i}', adult)
            save(atlas_dir, f'{species}_baby_{action}_{i}', adult.resize((BABY, BABY), Image.LANCZOS))

    summary = ', '.join(f'{a}×{built[a]}' for a, _ in ACTION_ROWS)
    print(f'{species} frames rebuilt（blobs {len(blobs)}＝主{len(main_blobs)}+碎{len(small_blobs)}，'
          f'碎块吸附 {len(small_blobs) - dropped} 丢弃 {dropped}；scale={scale:.3f}，'
          f'画布 {TARGET}×{TARGET} / 幼崽 {BABY}×{BABY}）：{summary}')


def main():
    for species, sheet_path in SHEETS:
        build(species, sheet_path)


if __name__ == '__main__':
    main()
