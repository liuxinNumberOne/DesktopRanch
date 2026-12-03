# 素材来源与授权登记

每个入库素材必须在此登记：目录、来源链接、作者、授权类型、是否允许嵌入 .app 再分发。

| 素材目录 | 来源 | 作者 | 授权 | 可嵌入分发 | 备注 |
|---|---|---|---|---|---|
| `Assets.xcassets/ui.spriteatlas/*` | 用户提供的 UI 物件图集（1374×1145，6 列 × 5 行 30 格，透明底）+ `Tools/build_ui_frames.py` 锈红噪点过滤/连通域切格；decor_fence/decor_sign/facility_beehive 三件由 `Tools/build_bamboo_beehive.py` 重切（限深洪泛去吸附红晕） | DesktopRanch | 自有（AI 生成） | ✅ | 一次替换全部场景物件与图标：house / lamp / decor ×3 / facility ×3 / coin / poop / medicine / food ×4 / icon ×3 / bee_fly ×2 / broom_walk ×4；替代原 Kenney 图标、自绘路灯/蜜蜂/扫帚/设施与 Kenney 合成小屋。装饰更名：木栅栏→小竹林、路牌→大竹林（id 不变，存档免迁移） |
| `Assets.xcassets/ui.spriteatlas/grass_0..3` | 同上 UI 物件图集行 1 的 4 个草丛变体 | DesktopRanch | 自有（AI 生成） | ✅ | 底边草地：`GrassStripNode` 把 4 种草丛沿牧场底边随机平铺并烘焙成整条纹理（替代原程序化贝塞尔草叶），高度为成年动物高度的 12.5%~22.5% |
| `Assets.xcassets/rabbit.spriteatlas/*` | 用户提供的平滑手绘风兔子动作图集（1524×1032，5 行 32 帧，透明底）+ `Tools/build_basic4_frames.py` 连通域切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 兔子，96px / 64px，线性过滤；idle ×6 / walk ×8 / eat ×6 / play ×6 / sleep ×6；替代原 Qwen 像素兔；源图 `rabbit_action_sheet_v2.png` |
| `Assets.xcassets/cat.spriteatlas/*` | 用户提供的平滑手绘风小猫动作图集（1524×1032，5 行 32 帧，透明底）+ `Tools/build_basic4_frames.py` 连通域切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 橘猫，96px / 64px，线性过滤；idle ×6 / walk ×8 / eat ×6 / play ×6 / sleep ×6；替代原 Qwen 像素猫；源图 `cat_action_sheet_v2.png` |
| `Assets.xcassets/fox.spriteatlas/*` | 用户提供的平滑手绘风狐狸动作图集（1523×1032，5 行 32 帧，透明底）+ `Tools/build_basic4_frames.py` 连通域切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 白狐，96px / 64px，线性过滤；idle ×6 / walk ×8 / eat ×6 / play ×6 / sleep ×6；替代原 Qwen 像素狐；源图 `fox_action_sheet_v2.png` |
| `Assets.xcassets/parrot.spriteatlas/*` | 用户提供的 ChatGPT 生成鹦鹉动作图集 + `Tools/build_parrot_frames.py` 清残渣/连通域切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 鹦鹉，96px / 64px，线性过滤；idle ×6 / fly ×8 / eat ×6 / play ×6 / play2 ×6；源图 `parrot_sheet_v1.png` |
| `Assets.xcassets/alpaca.spriteatlas/*` | 用户提供的毛绒风羊驼动作图集（1524×1032，5 行 32 帧，透明底）+ `Tools/build_alpaca_frames.py` 连通域切帧/碎块吸附/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 白色羊驼，96px / 64px，线性过滤；idle ×6 / walk ×8 / eat ×6 / play ×6（跳跃）/ play2 ×6（站立微笑）/ sleep ×2（复用 idle 前 2 帧）；无爬行与翻滚行（走路自动回退、正常睡觉）；源图 `alpaca_sheet_v1.png` |
| `Assets.xcassets/panda.spriteatlas/*` | 用户提供的毛绒风大熊猫动作图集（1390×1132，6 行 40 帧，透明底）+ `Tools/build_panda_frames_v2.py` 连通域切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 大熊猫，96px / 64px，线性过滤；idle ×6 / walk ×8 / crawl ×8 / eat ×6 / roll ×6 / play ×6 / play2 ×6（复用 eat 行），无睡姿不睡觉 |
| `Assets.xcassets/slime.spriteatlas/*` | 用户提供的史莱姆动作图集（8 列 × 5 行，普通 + 彩色两套）+ `Tools/build_slime_frames.py` 清噪/切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 史莱姆，96px / 64px，线性过滤；idle ×6 / walk ×8 / eat ×6 / play ×6 / play2 ×6；彩色（5 星）帧加 `_rainbow` 后缀；源图 `slime_sheet_v1.png`、`slime5_sheet_v1.png` |
| `Assets.xcassets/whale.spriteatlas/*` | 用户提供的可爱鲸鱼动作图集（8 列 × 11 行）+ `Tools/build_whale_frames.py` 切帧/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 鲸鱼，96px / 64px，线性过滤；idle ×6 / walk ×8 / play ×4 / eat ×6 / play2 ×6 / sleep ×2（复用待机帧）；源图 `whale_sheet_v2.png` |
| `Assets.xcassets/turtle.spriteatlas/*` | 用户提供的平滑手绘风乌龟动作图集（1523×1032，5 行 32 帧，透明底）+ `Tools/build_basic4_frames.py` 连通域切帧/碎块吸附/统一缩放 | DesktopRanch | 自有（AI 生成） | ✅ | 乌龟，96px / 64px，线性过滤；idle ×6 / walk ×8 / eat ×6 / play ×6（够高处叶子，悬空叶为小碎块按距离吸附）/ sleep ×6（缩壳）；替代原 Qwen 像素龟；源图 `turtle_action_sheet_v2.png` |

## 授权速查

- **CC0**（Kenney.nl 等）：可自由使用、修改、嵌入分发，无需署名。✅ 首选
- **CC-BY**：可嵌入分发，需在本文件署名。✅
- **itch.io 免费包**（如 Sprout Lands 免费版）：常见条款为"不可再分发素材本身"，嵌入 .app 分享给朋友前必须逐个核对 license 文件。⚠️ 拿不准就不用
- **AI 生成**：记录生成工具与提示词，修帧后视为自有素材。✅（本项目动物与场景物件均为 AI 生成：鹦鹉由 ChatGPT 生成（2026-10-31），鲸鱼/史莱姆/大熊猫/羊驼/兔/猫/狐/龟为用户提供源图（2026-10-30 ~ 11-01），其余动物来自硅基流动 `Qwen/Qwen-Image`（2026-10-23/26）；场景物件（小屋/路灯/草地/装饰/设施/金币/食物/图标/蜜蜂/扫帚）来自用户提供的 UI 物件图集（2026-10-31）；源图在 `assets/generated/`，最终帧由设计稿处理得到）
- **第三方游戏素材**：禁止提取或临摹。❌

## AI 生成记录

- 2026-11-01，用户提供的四张平滑手绘风动物动作图集（兔/猫/狐/龟，各约 1523×1032，名义 8 列 × 5 行 32 帧，透明底；源图存档 `rabbit_action_sheet_v2.png`、`cat_action_sheet_v2.png`、`fox_action_sheet_v2.png`、`turtle_action_sheet_v2.png`）：
  - 行序均为 idle / walk / eat / play / sleep，帧数 6/8/6/6/6；进食行各自叼草莓/胡萝卜/小鱼/树叶苹果，play 行为翻滚扑跳（乌龟为够高处叶子），sleep 行为蜷睡（乌龟缩壳）。play 帧接入后 `AnimalNode` 空闲随机行为自动掺入玩耍。
  - 诊断：alpha 通道干净（预览可见的白边/红黄镶边均为 alpha≤19 的不可见噪点，切帧前统一清零）；帧越界名义格线最多约 25px，不能按格切；乌龟 play 行叶子与龟身分离（6 个约 750px 小碎块）按距离吸附回帧，<250px 尘埃丢弃。
  - 用 `Tools/build_basic4_frames.py`（羊驼脚本范式）连通域切帧、全局统一比例（成年 96px、幼崽 64px）、脚底对齐写入 spriteatlas，旧 16px 像素帧全量替换；四种在 balance.json5 加 `art: "smooth"` 走线性过滤，与鹦鹉/熊猫/史莱姆/鲸鱼同一管线（羊驼成为唯一像素风动物）。

- 2026-10-31，用户提供的毛绒风羊驼动作图集（1524×1032，5 行 32 帧，非规则网格，透明底；源图存档 `alpaca_sheet_v1.png`）：
  - 行序 idle / walk / eat（低头吃草）/ play（前腿跳跃）/ play2（站立微笑），帧数 6/8/6/6/6；无爬行与翻滚行，`AnimalNode` 走路自动回退、且羊驼恢复睡觉（sleep 复用 idle 前 2 帧，与鲸鱼一致）。
  - 结构干净：32 个主连通域与行列精确对应、无粘连，帧缘无白色贴纸边（近白邻透明像素为 0），未做去白边处理；唯一的碎块是"叼草"帧边缘的草块，按"距主 blob < 60px 吸附"并入该帧。
  - 用 `Tools/build_alpaca_frames.py` 切帧：全局统一比例（成年 96px、幼崽 64px）、脚底对齐写入 spriteatlas；旧版 Qwen 像素羊驼（idle×2 / walk×4 / eat×2 / sleep×2 派生帧）全部被覆盖替代。
- 2026-10-31，用户提供的 UI 物件图集（1374×1145，6 列 × 5 行 30 格，透明底；源图存档 `ui_sheet_v1.png`），一次替换除动物外的全部位图素材：
  - 行序：农场小屋/路灯/草丛×4 ｜ 小花/木栅栏/路牌/蜂巢/布谷屋/立式扫帚 ｜ 金币/便便/药瓶/胡萝卜/苜蓿/苹果 ｜ 蜂蜜蛋糕/钱袋/爪印/扳手/蜜蜂×2 ｜ 扫帚动画帧×4。蜜蜂 2 帧、扫帚 4 帧继续做帧动画（组内统一画布底对齐，避免 `SKAction.animate` 关 resize 时的帧间拉伸）。
  - 图集带锈红色"出血"噪点，且素材本身含红部件（屋顶/苹果/药水/扫帚绳），不能按颜色一刀切：`Tools/build_ui_frames.py` 用"空间归属"清噪——只输出格内成员连通域的并集像素，游离碎块与锈红主导的小碎块（不吸附进任何格）自动丢弃；爪印脚趾、扫帚扬尘等设计性小碎块按"非锈红主导 + 距主 blob < 50px"吸附保留。
  - 入库尺寸策略：house/lamp/grass 原比例；装饰/设施/小图标 pad 方形（地面元素底对齐、小图标居中）。草地由 `GrassStripNode` 改为草丛贴图平铺（固定种子随机，烘焙整条纹理保持 1 个 draw call），替代原程序化贝塞尔草叶。
  - 补充（同日）：吸附在主体上的红晕是"空间归属"清噪的盲区，小竹林/大竹林/枯树蜂巢三件由 `Tools/build_bamboo_beehive.py` 重切——从透明背景沿红色系像素限深洪泛（≤10px），正好吃完贴边薄晕、不伤树皮深处的红棕；装饰更名小竹林/大竹林（蜂巢即新枯树挂蜂巢造型，仅换贴图不动 id 与配置结构）。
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

## 素材进度说明（2026-11-01）

基础版 5 种动物 + 大熊猫 AI 自定义宠物、史莱姆/鲸鱼/乌龟、便便、四种食物、药品、三个菜单图标和三件装饰已接入；9 种动物贴图与全部场景物件（小屋/路灯/草地/装饰/设施/金币/食物/图标/蜜蜂/扫帚）均为 AI 生成（动物来自 Qwen-Image 与用户提供的动作图集，场景物件来自用户提供的 UI 物件图集）。兔/猫/狐/龟已重绘为平滑手绘风（96px + 线性过滤），羊驼为唯一像素风动物。M3 素材已齐，待验收。
