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
| `Assets.xcassets/parrot.spriteatlas/*` | 用户提供的 ChatGPT 生成鹦鹉动作图集 + `Tools/build_parrot_frames.py` 清残渣/连通域切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 鹦鹉，96px / 64px，线性过滤；idle ×6 / fly ×8 / eat ×6 / play ×6 / play2 ×6；源图 `parrot_sheet_v1.png` |
| `Assets.xcassets/alpaca.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 白色羊驼，20×20 / 14×14，6 色；源图 `alpaca_idle_505.png` |
| `Assets.xcassets/panda.spriteatlas/*` | 用户提供的毛绒风大熊猫动作图集（1390×1132，6 行 40 帧，透明底）+ `Tools/build_panda_frames_v2.py` 连通域切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 大熊猫，96px / 64px，线性过滤；idle ×6 / walk ×8 / crawl ×8 / eat ×6 / roll ×6 / play ×6 / play2 ×6（复用 eat 行），无睡姿不睡觉 |
| `Assets.xcassets/slime.spriteatlas/*` | 用户提供的史莱姆动作图集（8 列 × 5 行，普通 + 彩色两套）+ `Tools/build_slime_frames.py` 清噪/切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 史莱姆，96px / 64px，线性过滤；idle ×6 / walk ×8 / eat ×6 / play ×6 / play2 ×6；彩色（5 星）帧加 `_rainbow` 后缀；源图 `slime_sheet_v1.png`、`slime5_sheet_v1.png` |
| `Assets.xcassets/whale.spriteatlas/*` | 用户提供的可爱鲸鱼动作图集（8 列 × 11 行）+ `Tools/build_whale_frames.py` 切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 鲸鱼，96px / 64px，线性过滤；idle ×6 / walk ×8 / play ×4 / eat ×6 / play2 ×6 / sleep ×2（复用待机帧）；源图 `whale_sheet_v2.png` |
| `Assets.xcassets/turtle.spriteatlas/*` | AI 生成设计稿（`Qwen/Qwen-Image`）+ 量化/修帧 | DesktopRanch | 自有（AI 生成） | ✅ | 乌龟，16×16 / 11×11，8 色；源图 `turtle_403.png` |

## 授权速查

- **CC0**（Kenney.nl 等）：可自由使用、修改、嵌入分发，无需署名。✅ 首选
- **CC-BY**：可嵌入分发，需在本文件署名。✅
- **itch.io 免费包**（如 Sprout Lands 免费版）：常见条款为"不可再分发素材本身"，嵌入 .app 分享给朋友前必须逐个核对 license 文件。⚠️ 拿不准就不用
- **AI 生成**：记录生成工具与提示词，修帧后视为自有素材。✅（本项目 9 种动物均为 AI 生成：鹦鹉由 ChatGPT 生成（2026-10-31），鲸鱼/史莱姆/大熊猫为用户提供源图（2026-10-30/31），其余来自硅基流动 `Qwen/Qwen-Image`（2026-10-23/26）；源图在 `assets/generated/`，最终帧由设计稿处理得到）
- **原作素材**：禁止。❌

## AI 生成记录

- 2026-10-31，用户提供的 ChatGPT 生成鹦鹉动作图集（1524×1032，名义 8 列 × 5 行；源图存档 `parrot_sheet_v1.png`）：
  - 行序 idle / fly / eat / play / play2，帧数 6/8/6/6/6。鸟画得比名义格子大、左右越界但不互相接触，固定网格切图会切进邻居，改用整行连通域分割（面积阈值滤尘点、按质心定帧序）；每帧以统一窗口"脚底锚定 + 质心居中"合成。
  - AI 放大残渣（纯色红/黄/绿/青/蓝通道错位鬼影 + 灰雾）全部 alpha < 60，截断即净；成年 96px、幼崽 64px，替代原 Qwen 像素鹦鹉与自绘扇翅帧。
- 2026-10-31，用户提供的毛绒风大熊猫动作图集（1390×1132，6 行 40 帧，非规则网格，透明底；源图存档 `panda_action_sheet_v3.png`）：
  - 行顺序 idle / walk / crawl / eat / roll / play，帧数 6/8/8/6/6/6；play2 与 eat 共用坐吃竹子行，与上一版一致；无睡姿，大熊猫仍不实现睡觉行为。roll 行取仰卧抱团帧当球，完整 360° 由 `AnimalNode` 自转补足。
  - 用 `Tools/build_panda_frames_v2.py` 做 alpha 连通域切帧（非规则网格，按 y 重叠聚行、行内按 x 排序）、全局统一比例（成年 96px、幼崽 64px）、脚底对齐写入 spriteatlas；图集无白色描边残留（诊断：与透明区连通的近白像素仅 10 个），未做去白边处理。替代上一版扁平卡通图集（`Tools/build_panda_frames.py` 保留作历史参考）。
- 2026-10-30，用户提供的史莱姆动作图集两套（各 1524×1032，8 列 × 5 行，格约 190.5×206.4，含极淡网格线与青色噪点）：
  - `exec-6780885e`（普通品质，源图存档 `slime_sheet_v1.png`）与 `exec-76387ae9`（彩色 5 星，源图存档 `slime5_sheet_v1.png`）行序均为 idle / walk / eat / play / play2；普通版进食行带草莓、彩色版带珍珠；两张图共用同一缩放比例，保证两种皮肤屏上一样大。
  - 用 `Tools/build_slime_frames.py` 清除 alpha < 60 的噪点与网格线残渣、按行联合包围盒切帧、全局统一比例（成年 96px、幼崽 64px）、底边对齐；彩色帧以 `_rainbow` 后缀并入同一 `slime.spriteatlas`（ARCHITECTURE 7.x 约定，缺失自动回退普通帧），替代原 Qwen 像素史莱姆。
- 2026-10-30，用户提供的可爱鲸鱼"泡泡"动作图集（1536×2288，8 列 × 11 行，每格 192×208，透明底；源图 `whale_sheet_v2.png`，行内容见《全状态总览》）：
  - 接入 5 行：idle ×6 / 游动朝右 ×8（walk，朝左由节点翻面）/ 挥鳍 ×4（play）/ 鳍到嘴边 ×6（eat）/ 拍鳍 ×6（play2）；朝左、跳跃、委屈、等待、张望各行未使用。sleep 复用 idle 前 2 帧，与基础 5 种动物一致。
  - 用 `Tools/build_whale_frames.py` 按行联合包围盒切帧（行内各帧共享窗口，保留帧间相对位移）、全局统一比例（成年 96px、幼崽 64px）、底边对齐写入 spriteatlas，替代原僵尸位（`zombie.spriteatlas` 已删除，存档迁移 v3→v4 把 speciesID `zombie` 改写为 `whale`）。
- 2026-10-26，用户提供的扁平卡通大熊猫动作图集（2048×1792，8 列 × 7 行，每格 256×256，透明底）：
  - 行顺序 idle / walk / crawl / roll / play / play2（抱竹笋）/ 与翻滚行重复的第 7 行；play2 与 eat 共用抱竹笋行；第 7 行没有可用睡姿，因此大熊猫暂不实现睡觉行为。roll 行取抱团帧，完整 360° 由 `AnimalNode` 自转补足。
  - 用 `Tools/build_panda_frames.py` 去白色虚线描边、按全局统一比例缩放（成年 96px、幼崽 64px）、脚底对齐后写入 spriteatlas，替代原先"7 张单姿态设计稿 + 派生帧"。
  - 旧版单姿态设计稿（`Tools/generate_panda_poses.py` 内的提示词）仅作历史参考，不再参与出图。
- 2026-10-26，硅基流动 `Qwen/Qwen-Image`，扁平卡通大熊猫（7 个姿态，各 1 张设计稿）：
  - 通用负向提示词："水印，文字，英文字母，签名，logo，阴影，地面阴影，背景，多个角色，裁切，多余肢体，模糊，写实，3D"
  - idle / play / eat / walk / crawl / roll / sleep 各自提示词见 `Tools/generate_panda_poses.py`（脚本内 `PROMPTS`），
    生成后用 `Tools/build_panda_frames.py` 去白底、去右下角平台水印、切帧、缩放并写入 spriteatlas。
  - 说明：多帧动画由单张设计稿派生（浮动/倾斜/旋转），如需逐帧精修可在该脚本里替换。
- 2026-10-23，硅基流动 `Qwen/Qwen-Image`，史莱姆/乌龟（seed 401/403；僵尸 seed 402 源图随物种改名鲸鱼弃用）：
  - 史莱姆 `slime_401.png`："像素风游戏精灵，侧面视角，圆滚滚的绿色史莱姆，果冻状身体，大眼睛，微笑，没有四肢，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 乌龟 `turtle_403.png`："像素风游戏精灵，侧面视角，可爱的乌龟，绿色龟壳，短腿，慢悠悠，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
- 2026-10-23，硅基流动 `Qwen/Qwen-Image`，基础 5 种动物（待机设计稿；走路帧由待机帧腿部移动生成）：
  - 兔子 `rabbit_round_idle_506.png`（seed 506）："像素风游戏精灵，侧面视角，圆滚滚胖乎乎的可爱兔子，短腿，大屁股，长耳朵，圆身体，短尾巴，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 蓝灰猫 `cat_blue_idle_507.png`（seed 507）："像素风游戏精灵，侧面视角，可爱的小猫，站立，蓝灰色毛发，三角耳，长尾巴，圆脸，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 狐狸 `fox_idle_503.png`（seed 503）："像素风游戏精灵，侧面视角，可爱的狐狸，站立，尖耳朵，大尾巴，橙色和白色配色，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 鹦鹉 `parrot_idle_504.png`（seed 504）："像素风游戏精灵，侧面视角，可爱的鹦鹉，站立，圆身体，弯喙，收拢的翅膀，绿色和红色配色，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"
  - 白色羊驼 `alpaca_idle_505.png`（seed 505）："像素风游戏精灵，侧面视角，可爱的白色羊驼，站立，长脖子，蓬松身体，小耳朵，朝右，全身，纯白背景，1像素深色描边，有限色板（8-12色），平涂，无抗锯齿，无地面阴影，居中，16位像素游戏素材"

## CC-BY 署名

当前版本没有使用 CC-BY 素材（原 LPC llama 已替换为 AI 生成的白色羊驼）。

## 素材进度说明（2026-10-30）

基础版 5 种动物 + 大熊猫 AI 自定义宠物、史莱姆/鲸鱼/乌龟、便便、四种食物、药品、三个菜单图标和三件装饰已接入；9 种动物贴图均为 AI 生成，道具/菜单/装饰图标来自 Kenney Tiny Farm/Town/Dungeon（CC0），路灯/草地/设施图标为自绘。M3 素材已齐，待验收。
