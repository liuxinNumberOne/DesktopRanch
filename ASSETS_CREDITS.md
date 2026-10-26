# 素材来源与授权登记

每个入库素材必须在此登记：目录、来源链接、作者、授权类型、是否允许嵌入 .app 再分发。

| 素材目录 | 来源 | 作者 | 授权 | 可嵌入分发 | 备注 |
|---|---|---|---|---|---|
| `Assets.xcassets/ui.spriteatlas/coin` | [Kenney Tiny Town](https://kenney.nl/assets/tiny-town)（OpenGameArt 镜像 `kenney_tiny-town.zip`，tile_0093） | Kenney | CC0 | ✅ | 金色代币，作地面金币 |
| `Assets.xcassets/ui.spriteatlas/food_carrot` | [Kenney Tiny Farm](https://kenney.nl/assets/tiny-farm)（OpenGameArt 镜像 `kenney_tiny-farm.zip`，tile_0008） | Kenney | CC0 | ✅ | 胡萝卜 |
| `Assets.xcassets/ui.spriteatlas/food_alfalfa` | Kenney Tiny Farm tile_0039 | Kenney | CC0 | ✅ | 苜蓿草（绿色叶菜） |
| `Assets.xcassets/ui.spriteatlas/food_apple` | Kenney Tiny Farm tile_0044 | Kenney | CC0 | ✅ | 苹果 |
| `Assets.xcassets/ui.spriteatlas/food_honey_cake` | Kenney Tiny Farm tile_0055 | Kenney | CC0 | ✅ | 蜂蜜蛋糕（圆派造型） |
| `Assets.xcassets/ui.spriteatlas/poop` | Kenney Tiny Farm tile_0043 | Kenney | CC0 | ✅ | 便便堆 |
| `Assets.xcassets/ui.spriteatlas/medicine` | [Kenney Tiny Dungeon](https://kenney.nl/assets/tiny-dungeon)（OpenGameArt 镜像 `kenney_tinydungeon.zip`，tile_0115） | Kenney | CC0 | ✅ | 红色药瓶，作药品图标 |
| `Assets.xcassets/ui.spriteatlas/icon_shop` | Kenney Tiny Town tile_0094 | Kenney | CC0 | ✅ | 钱袋，商店菜单图标 |
| `Assets.xcassets/ui.spriteatlas/icon_pasture` | Kenney Tiny Farm tile_0120 | Kenney | CC0 | ✅ | 奶牛，牧场菜单图标 |
| `Assets.xcassets/ui.spriteatlas/icon_settings` | Kenney Tiny Town tile_0105 | Kenney | CC0 | ✅ | 锤子，设置菜单图标 |
| `Assets.xcassets/ui.spriteatlas/house` | Kenney Tiny Town tile_0072 / 0074 / 0092 合成 | Kenney | CC0 | ✅ | 小屋 HUD 背景；已裁掉透明留白并按宽度等比贴底 |
| `Assets.xcassets/ui.spriteatlas/lamp` | 自绘像素路灯（对齐 Tiny 描边风格） | DesktopRanch | 自有 | ✅ | Tiny 系列无现成路灯 |
| 草地（不占素材文件） | 运行时用 NSBezierPath 程序化绘制写实细长草叶，每丛 2~3 片 | DesktopRanch | 自有 | ✅ | 无位图素材，随窗口宽度/高度重绘 |
| `Assets.xcassets/ui.spriteatlas/bee_fly_0..1` | 自绘像素小蜜蜂飞行 2 帧（9×7，扇翅） | DesktopRanch | 自有 | ✅ | M3 蜂巢放蜂 |
| `Assets.xcassets/ui.spriteatlas/broom_walk_0..3` | 自绘像素立式扫帚走动/打扫 4 帧（14×26） | DesktopRanch | 自有 | ✅ | M3 魔法扫帚动画（含扬尘） |
| `Assets.xcassets/ui.spriteatlas/facility_beehive` | 自绘像素蜂巢（16×16） | DesktopRanch | 自有 | ✅ | M3 金钱蜂巢图标 |
| `Assets.xcassets/ui.spriteatlas/facility_broom` | 自绘像素扫帚（16×16） | DesktopRanch | 自有 | ✅ | M3 魔法扫帚图标 |
| `Assets.xcassets/ui.spriteatlas/facility_cuckoo` | 自绘像素布谷屋（16×16） | DesktopRanch | 自有 | ✅ | M3 布谷屋图标 |
| `Assets.xcassets/ui.spriteatlas/decor_flower` | Kenney Tiny Farm tile_0083 | Kenney | CC0 | ✅ | M3 装饰：小花 |
| `Assets.xcassets/ui.spriteatlas/decor_fence` | Kenney Tiny Town tile_0044 | Kenney | CC0 | ✅ | M3 装饰：木栅栏 |
| `Assets.xcassets/ui.spriteatlas/decor_sign` | Kenney Tiny Town tile_0104 | Kenney | CC0 | ✅ | M3 装饰：路牌 |
| `Assets.xcassets/rabbit.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 兔子，14×14 / 10×10，6 色；源图 `rabbit_round_idle_506.png` |
| `Assets.xcassets/cat.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 蓝灰猫，14×14 / 10×10，8 色；源图 `cat_blue_idle_507.png` |
| `Assets.xcassets/fox.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 狐狸，16×16 / 11×11，6 色；源图 `fox_idle_503.png` |
| `Assets.xcassets/parrot.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧；飞行帧为自绘像素 | DesktopRanch | 自有（AI 生成 + 自绘） | ✅ | 鹦鹉，12×12 / 9×9，8 色；源图 `parrot_idle_504.png`；`fly_0..3` 为自绘 4 帧扇翅（翅膀上/平/下/平） |
| `Assets.xcassets/alpaca.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 白色羊驼，20×20 / 14×14，6 色；源图 `alpaca_idle_505.png` |
| `Assets.xcassets/panda.spriteatlas/*` | 用户提供的扁平卡通大熊猫动作图集（8 列 × 7 行）+ `Tools/build_panda_frames.py` 去白边/切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 大熊猫，96px / 64px，线性过滤；idle / walk / crawl / roll / play / play2 / eat 各 8 帧（无睡姿） |
| `Assets.xcassets/slime.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 史莱姆，12×12 / 9×9，6 色；源图 `slime_401.png` |
| `Assets.xcassets/zombie.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 僵尸，18×18 / 13×13，8 色；源图 `zombie_402.png` |
| `Assets.xcassets/turtle.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 乌龟，16×16 / 11×11，8 色；源图 `turtle_403.png` |

## 授权速查

- **CC0**（Kenney.nl 等）：可自由使用、修改、嵌入分发，无需署名。✅ 首选
- **CC-BY**：可嵌入分发，需在本文件署名。✅
- **itch.io 免费包**（如 Sprout Lands 免费版）：常见条款为"不可再分发素材本身"，嵌入 .app 分享给朋友前必须逐个核对 license 文件。⚠️ 拿不准就不用
- **AI 生成**：记录生成工具与提示词，修帧后视为自有素材。✅（本项目 9 种动物：硅基流动 `Qwen/Qwen-Image`，2026-10-23；源图在 `assets/generated/`，最终像素帧由设计稿量化修帧得到）
- **原作素材**：禁止。❌

## AI 生成记录

- 2026-10-26，用户提供的扁平卡通大熊猫动作图集（2048×1792，8 列 × 7 行，每格 256×256，透明底）：
  - 行顺序 idle / walk / crawl / roll / play / play2（抱竹笋）/ 与翻滚行重复的第 7 行；play2 与 eat 共用抱竹笋行；第 7 行没有可用睡姿，因此大熊猫暂不实现睡觉行为。roll 行取抱团帧，完整 360° 由 `AnimalNode` 自转补足。
  - 用 `Tools/build_panda_frames.py` 去白色虚线描边、按全局统一比例缩放（成年 96px、幼崽 64px）、脚底对齐后写入 spriteatlas，替代原先"7 张单姿态设计稿 + 派生帧"。
  - 旧版单姿态设计稿（`Tools/generate_panda_poses.py` 内的提示词）仅作历史参考，不再参与出图。
- 2026-10-26，硅基流动 `Qwen/Qwen-Image`，扁平卡通大熊猫（7 个姿态，各 1 张设计稿）：
  - 通用负向提示词："水印，文字，英文字母，签名，logo，阴影，地面阴影，背景，多个角色，裁切，多余肢体，模糊，写实，3D"
  - idle / play / eat / walk / crawl / roll / sleep 各自提示词见 `Tools/generate_panda_poses.py`（脚本内 `PROMPTS`），
    生成后用 `Tools/build_panda_frames.py` 去白底、去右下角平台水印、切帧、缩放并写入 spriteatlas。
  - 说明：多帧动画由单张设计稿派生（浮动/倾斜/旋转），如需逐帧精修可在该脚本里替换。
- 2026-10-23，硅基流动 `Qwen/Qwen-Image`，史莱姆/僵尸/乌龟（各 seed 401/402/403）：
  - 史莱姆 `slime_401.png`："像素风游戏精灵，侧面视角，圆滚滚的绿色史莱姆，果冻状身体，大眼睛，微笑，没有四肢，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 僵尸 `zombie_402.png`："像素风游戏精灵，侧面视角，可爱的小僵尸宠物，灰绿色皮肤，黑色眼圈，破烂衣服，短手短脚，站立，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 乌龟 `turtle_403.png`："像素风游戏精灵，侧面视角，可爱的乌龟，绿色龟壳，短腿，慢悠悠，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
- 2026-10-23，硅基流动 `Qwen/Qwen-Image`，基础 5 种动物（待机设计稿；走路帧由待机帧腿部移动生成）：
  - 兔子 `rabbit_round_idle_506.png`（seed 506）："像素风游戏精灵，侧面视角，圆滚滚胖乎乎的可爱兔子，短腿，大屁股，长耳朵，圆身体，短尾巴，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 蓝灰猫 `cat_blue_idle_507.png`（seed 507）："像素风游戏精灵，侧面视角，可爱的小猫，站立，蓝灰色毛发，三角耳，长尾巴，圆脸，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 狐狸 `fox_idle_503.png`（seed 503）："像素风游戏精灵，侧面视角，可爱的狐狸，站立，尖耳朵，大尾巴，橙色和白色配色，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 鹦鹉 `parrot_idle_504.png`（seed 504）："像素风游戏精灵，侧面视角，可爱的鹦鹉，站立，圆身体，弯喙，收拢的翅膀，绿色和红色配色，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 白色羊驼 `alpaca_idle_505.png`（seed 505）："像素风游戏精灵，侧面视角，可爱的白色羊驼，站立，长脖子，蓬松身体，小耳朵，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"

## CC-BY 署名

当前版本没有使用 CC-BY 素材（原 LPC llama 已替换为 AI 生成的白色羊驼）。

## 素材进度说明（2026-10-23）

基础版 5 种动物 + 大熊猫 AI 自定义宠物、史莱姆/僵尸/乌龟、便便、四种食物、药品、三个菜单图标和三件装饰已接入；9 种动物贴图均为 AI 生成（Qwen-Image），道具/菜单/装饰图标来自 Kenney Tiny Farm/Town/Dungeon（CC0），路灯/草地/设施图标为自绘。M3 素材已齐，待验收。
