# 桌面牧场 DesktopRanch

一款仿 Steam《动物栏：桌面牧场》(Tiny Pasture) 的 macOS 桌面放置养成游戏：屏幕底端一条像素牧场，买小动物、喂食互动、长大掉金币、拉粑粑会生病、扩建栏位。**仅供自用与朋友分享，不发布、不商用。**

## 文档导航

| 文档 | 内容 | 权威范围 |
|---|---|---|
| [GDD.md](GDD.md) | 原作系统拆解、我方设计决策 D1~D13、规则与数值初值、版本范围与里程碑 | 玩法规则 |
| [balance.json5](DesktopRanch/Resources/Data/balance.json5) | 全部游戏数值，带中文注释，可直接手改 | 数值（唯一来源） |
| [ARCHITECTURE.md](ARCHITECTURE.md) | 硬约束、架构决策 A1~A13、分层与依赖、数据流、存档、渲染与输入、测试、数据模型与 JSON Schema、实施拆解、版本控制约定、风险 | 工程实现 |
| [AGENTS.md](AGENTS.md) | AI 协作者执行规则 | 协作流程 |
| [ASSETS_CREDITS.md](ASSETS_CREDITS.md) | 素材来源与授权登记 | 素材合规 |

## 玩法一览（详见 GDD）

- 屏幕底部常驻条状牧场，不遮挡工作，空白处点击穿透；右侧小屋显示金币、打开商店/牧场/设置，左侧路灯一键收起
- 开局送一只兔子幼崽；撒食物喂养，动物自己跑去吃，吃饱长得快
- 动物把金币攒进钱袋，点击收取；钱袋满了金币掉地上，鼠标划过即拾取
- 动物会拉便便、会饿，照顾不好会生病，需要清理和喂药
- 金币买更多动物（明码标价选品质）、扩建栏位
- 完整版：设施自动化、装饰、牧场长度/位置调节

**基础版 v1.0**（M1 + M2）对齐原作 Demo 体验：5 种动物 + 上述除完整版以外的全部玩法。

## 技术栈（已确定）

| 项 | 选择 |
|---|---|
| 语言/框架 | Swift 5 language mode，纯 AppKit + SpriteKit，不用 SwiftUI |
| 部署目标 | macOS 12 Monterey，Universal Binary（arm64 + x86_64） |
| 依赖 | 零第三方依赖 |
| 签名 | ad-hoc（Sign to Run Locally），不公证 |
| 存档 | Codable → JSON，`~/Library/Application Support/DesktopRanch/` |

架构概要：GameCore（纯 Foundation 逻辑层，独立 framework + 单测）↔ 命令/事件 ↔ Render（SpriteKit）/ UI（AppKit 浮动面板）/ Window（透明置顶条）。完整设计见 [ARCHITECTURE.md](ARCHITECTURE.md)。

## 美术方案

| 来源 | 用途 | 授权注意 |
|---|---|---|
| Kenney.nl | 素材主体 | CC0，可自由嵌入分发 |
| itch.io 免费像素包（如 Sprout Lands） | 补充 | 免费版多为"不可再分发"，嵌入前须逐个核对，登记进 `ASSETS_CREDITS.md` |
| OpenGameArt.org | 补充 | 只选 CC0/CC-BY，CC-BY 需署名 |
| AI 生成 | 自定义宠物 | 单帧立绘 → 少量手工修帧（idle 2 帧、walk 4 帧）→ 其余动作靠代码动画 |

红线：不得临摹/提取《动物栏：桌面牧场》原素材；玩法机制可借鉴，美术与文案必须原创。

## 里程碑

玩法需求见 GDD 第四节，工程内容与验收见 ARCHITECTURE 第十节。

- [x] **M0 技术验证**：透明置顶条状窗口 + 占位精灵走动 + 点击穿透 + 菜单栏控制
- [x] **M0.5 工程基建**：`.gitignore`、GameCore framework + 单测 target、多实体穿透判定、隐藏时暂停渲染、屏幕变化重排
- [x] **M1 核心循环**（占位美术）：小屋菜单、商店、开局赠兔、饱腹投喂、成长、钱袋收币与划过拾取、栏位扩建/放归、牧场面板、存档/离线结算
- [x] **M2 照料与互动 + 素材** → **基础版 v1.0**：便便/生病/药品、拖拽/中键跟随/右键详情、路灯收起、设置基础项、鹦鹉/羊驼/大熊猫、正式像素素材。已合入 `main` 并打 `v1.0.0`
- [ ] **M3 扩展**：设施三件套、剩余 3 种动物、牧场长度/位置调节、装饰已完成；性能已复测（未达 1% 红线，已按决定空闲降到 5fps），待实机验收
- [ ] **M4 打磨与打包**：图鉴、全局快捷键、音效、登录项引导、Universal Release 打包

## 性能记录

红线：常驻 CPU < 1%，内存 < 100MB，渲染 30fps 上限。

| 里程碑 | 空闲 CPU | 交互 CPU | 内存 | 备注 |
|---|---|---|---|---|
| M0 | ~4% | - | ~51MB | 未做暂停/降帧；含 20Hz 穿透轮询 |
| M0.5 | ~3% | - | ~69MB | 隐藏后 CPU 0.0%、内存 ~24MB（footprint；可见态含 46MB 图形）；空闲降帧未做 |
| M1 | ~1.5% | ~5–7% | ~77MB | 空闲 10s 后 15fps、交互 30fps；屏幕锁定/隐藏 0.0%、~30MB；已阻止 App Nap |
| M2 | ~5% | 未测 | ~65MB RSS | Debug，启动约 20 秒后光标不在牧场上连采 5 次（4.4–5.3%）。可见时已降到 15fps，仍高于 1% 红线；隐藏/锁屏沿用 M1 的 0%。画面需你看一眼 |
| M3 | ~4.1% | ~7–11% | ~20–55MB RSS | Debug、20 只动物、2026-10-28 实测（15s CPU 时间采样）：空闲 10fps / 光标在牧场或交互时 30fps；Release 空闲 10fps 实测约 3.9%（5fps 时 2.2%）。1% 红线未达成：降帧最低约 2%，暂停渲染 0.33% 但会冻结画面，已确认暂不采用 |

## 构建与运行

```bash
# 构建（Debug）
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Debug build

# 单元测试（GameCoreTests）
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch test

# Universal Release
xcodebuild -project DesktopRanch.xcodeproj -scheme DesktopRanch -configuration Release build
# 产物: DerivedData/.../Build/Products/Release/DesktopRanch.app → zip 发给朋友
```

也可直接用 Xcode 打开 `DesktopRanch.xcodeproj` 运行。启动后无 Dock 图标（LSUIElement），牧场出现在屏幕底部，菜单栏叶子图标可控制显示/隐藏与退出。

**朋友安装说明**：解压后首次打开需 右键 → 打开（ad-hoc 签名未公证），或执行 `xattr -d com.apple.quarantine DesktopRanch.app`。要求 macOS 12 及以上。
